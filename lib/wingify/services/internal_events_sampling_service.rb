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

require_relative '../utils/internal_events_sampling_util'

# Applies sampling rules for internal SDK events:
# vwo_sdkUsageStats and sampled vwo_sdkDebug.
class InternalEventsSamplingService
  # Creates a sampling service.
  #
  # @param random_value_provider [Proc, nil] Optional supplier returning a value in [0, 1)
  #   for sampling checks; overridable in tests.
  def initialize(random_value_provider = nil)
    # Use Kernel#rand by default; inject a custom provider when testing
    @random_value_provider = random_value_provider || -> { rand }
  end

  # Determines whether the usage-stats event should be sent.
  # On server, always sends unless alwaysApplySampling.server is enabled.
  #
  # @param settings [SettingsModel, nil] Parsed settings from the server
  # @return [Boolean] true when the usage-stats event should be sent
  def should_send_usage_stats_event(settings)
    # Skip the percent check when alwaysApplySampling.server is off
    return true unless InternalEventsSamplingUtil.should_apply_sampling(settings)

    usage_stats_sampling_percent = InternalEventsSamplingUtil.get_usage_stats_sampling_percent(settings)
    InternalEventsSamplingUtil.passes_sampling_percent(usage_stats_sampling_percent, @random_value_provider.call)
  end

  # Determines whether a sampled debug event should be sent.
  # Only called for msg_t keys in the sampled set; always-send keys bypass this.
  #
  # @param settings [SettingsModel, nil] Parsed settings from the server
  # @return [Boolean] true when the sampled debug event should be sent
  def should_send_sampled_debug_event(settings)
    # Skip the percent check when alwaysApplySampling.server is off
    return true unless InternalEventsSamplingUtil.should_apply_sampling(settings)

    debug_sampling_percent = InternalEventsSamplingUtil.get_debug_event_sampling_percent(settings)
    InternalEventsSamplingUtil.passes_sampling_percent(debug_sampling_percent, @random_value_provider.call)
  end
end
