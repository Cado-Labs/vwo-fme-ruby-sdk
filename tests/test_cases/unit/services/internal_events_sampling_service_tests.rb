# Copyright 2024-2026 Wingify Software Pvt. Ltd.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#    http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

require 'minitest/autorun'
require_relative '../../../../lib/wingify/constants/constants'
require_relative '../../../../lib/wingify/models/settings/settings_model'
require_relative '../../../../lib/wingify/utils/internal_events_sampling_util'
require_relative '../../../../lib/wingify/services/internal_events_sampling_service'

# Unit tests for internal SDK event sampling.
#
# Covers two layers:
# - InternalEventsSamplingUtil — reads DaCDN sampling config and evaluates pure sampling math
# - InternalEventsSamplingService — applies send/drop decisions for usage-stats and sampled debug events
#
# Sampling config shape from settings:
# {
#   "sampling": {
#     "usage": { "server": 20 },
#     "debug": { "server": 50 }
#   },
#   "alwaysApplySampling": { "server": true }
# }
#
# On the Ruby server SDK, only server runtime values are consumed at send time.
class InternalEventsSamplingServiceTest < Minitest::Test
  def setup
    # Reusable settings with usage=20%, debug=50%, alwaysApplySampling.server=true
    @mock_sampling_settings = create_mock_sampling_settings
  end

  # Builds a representative SettingsModel for sampling tests.
  def create_mock_sampling_settings
    SettingsModel.new(
      'sdkKey' => 'test-sdk-key',
      'accountId' => 1,
      'version' => 1,
      'features' => [],
      'campaigns' => [],
      'sdkMetaInfo' => { 'wasInitializedEarlier' => false },
      'alwaysApplySampling' => { 'server' => true },
      'sampling' => {
        'usage' => { 'server' => 20 },
        'debug' => { 'server' => 50 }
      }
    )
  end

  def empty_settings
    SettingsModel.new(
      'sdkKey' => 'test-sdk-key',
      'accountId' => 1,
      'version' => 1,
      'features' => [],
      'campaigns' => []
    )
  end

  # --- InternalEventsSamplingUtil: defaults and config parsing ---

  def test_server_default_sampling_is_used_when_value_missing
    # Default server sampling percent is 10 when config is missing or out of range [0, 100]
    assert_in_delta(
      Constants::INTERNAL_EVENTS_DEFAULT_SAMPLING_PERCENT_SERVER,
      InternalEventsSamplingUtil.get_default_sampling_percent,
      0.0001
    )
    assert_in_delta(10, InternalEventsSamplingUtil.normalize_sampling_percent(nil), 0.0001)
    assert_in_delta(10, InternalEventsSamplingUtil.normalize_sampling_percent(150.0), 0.0001)
  end

  def test_runtime_defaults_are_used_when_sampling_absent
    # Empty settings should fall back to the server default for both usage and debug categories
    assert_in_delta(10, InternalEventsSamplingUtil.get_usage_stats_sampling_percent(empty_settings), 0.0001)
    assert_in_delta(10, InternalEventsSamplingUtil.get_debug_event_sampling_percent(empty_settings), 0.0001)
  end

  def test_usage_stats_sampling_is_read_for_server_runtime
    assert_in_delta(20, InternalEventsSamplingUtil.get_usage_stats_sampling_percent(@mock_sampling_settings), 0.0001)
  end

  def test_always_apply_sampling_server_is_read_from_settings
    assert InternalEventsSamplingUtil.should_apply_sampling(@mock_sampling_settings)
    # Missing alwaysApplySampling defaults to false
    refute InternalEventsSamplingUtil.should_apply_sampling(empty_settings)
  end

  # --- InternalEventsSamplingUtil: sampling math and debug key classification ---

  def test_sampling_passes_within_threshold
    # 0.1 maps to bucket 10, which is within a 20% threshold
    assert InternalEventsSamplingUtil.passes_sampling_percent(20, 0.1)
  end

  def test_sampling_fails_above_threshold
    # 0.99 maps to bucket 99, which exceeds a 20% threshold
    refute InternalEventsSamplingUtil.passes_sampling_percent(20, 0.99)
  end

  def test_sampled_debug_keys_are_detected
    # High-volume missing-resource msg_t keys that go through debug sampling before send
    assert InternalEventsSamplingUtil.is_sampled_debug_error_template_key('EVENT_NOT_FOUND')
    assert InternalEventsSamplingUtil.is_sampled_debug_error_template_key('FEATURE_NOT_FOUND')
  end

  def test_non_sampled_debug_keys_are_not_detected
    # Keys outside the sampled set are always sent (ALWAYS_SEND)
    refute InternalEventsSamplingUtil.is_sampled_debug_error_template_key('INVALID_OPTIONS')
    refute InternalEventsSamplingUtil.is_sampled_debug_error_template_key('EXECUTION_FAILED')
    refute InternalEventsSamplingUtil.is_sampled_debug_error_template_key('NETWORK_CALL_FAILED')
    refute InternalEventsSamplingUtil.is_sampled_debug_error_template_key('')
  end

  # --- InternalEventsSamplingService: usage-stats send decisions ---

  def test_usage_stats_always_send_when_always_apply_sampling_false
    # Fixed random value; sampling gate is bypassed entirely when alwaysApplySampling.server is false
    sampling_service = InternalEventsSamplingService.new(-> { 0.0 })
    settings = SettingsModel.new(
      'sdkKey' => 'test-sdk-key',
      'accountId' => 1,
      'version' => 1,
      'features' => [],
      'campaigns' => [],
      'alwaysApplySampling' => { 'server' => false },
      # Even with 0% configured, event should still send because sampling is not applied
      'sampling' => { 'usage' => { 'server' => 0 } }
    )

    assert sampling_service.should_send_usage_stats_event(settings)
  end

  def test_usage_stats_sampling_applies_when_always_apply_sampling_true
    # random=1.0 always fails sampling; with 0% usage threshold the event is dropped
    sampling_service = InternalEventsSamplingService.new(-> { 1.0 })
    settings = SettingsModel.new(
      'sdkKey' => 'test-sdk-key',
      'accountId' => 1,
      'version' => 1,
      'features' => [],
      'campaigns' => [],
      'alwaysApplySampling' => { 'server' => true },
      'sampling' => { 'usage' => { 'server' => 0 } }
    )

    refute sampling_service.should_send_usage_stats_event(settings)
  end

  # --- InternalEventsSamplingService: sampled debug send decisions ---

  def test_sampled_debug_events_always_send_when_always_apply_sampling_false
    sampling_service = InternalEventsSamplingService.new(-> { 1.0 })
    settings = SettingsModel.new(
      'sdkKey' => 'test-sdk-key',
      'accountId' => 1,
      'version' => 1,
      'features' => [],
      'campaigns' => [],
      'alwaysApplySampling' => { 'server' => false },
      'sampling' => { 'debug' => { 'server' => 0 } }
    )

    assert sampling_service.should_send_sampled_debug_event(settings)
  end

  def test_sampled_debug_events_apply_debug_sampling_when_always_apply_sampling_true
    # mock_sampling_settings has debug.server=50%, alwaysApplySampling.server=true; random=0.0 always passes
    sampling_service = InternalEventsSamplingService.new(-> { 0.0 })
    assert sampling_service.should_send_sampled_debug_event(@mock_sampling_settings)
  end

  def test_sampled_debug_events_blocked_when_always_apply_sampling_true_and_sampling_zero
    sampling_service = InternalEventsSamplingService.new(-> { 1.0 })
    settings = SettingsModel.new(
      'sdkKey' => 'test-sdk-key',
      'accountId' => 1,
      'version' => 1,
      'features' => [],
      'campaigns' => [],
      'alwaysApplySampling' => { 'server' => true },
      'sampling' => { 'debug' => { 'server' => 0 } }
    )

    refute sampling_service.should_send_sampled_debug_event(settings)
  end
end
