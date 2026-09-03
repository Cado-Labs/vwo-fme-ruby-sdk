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

require_relative '../constants/constants'
require_relative '../constants/sampled_debug_error_template_keys'

# Helpers for reading and applying internal-events sampling settings.
class InternalEventsSamplingUtil
  class << self
    # Returns the default server sampling percentage when settings omit the value.
    #
    # @return [Float] Default sampling percentage (10.0)
    def get_default_sampling_percent
      Constants::INTERNAL_EVENTS_DEFAULT_SAMPLING_PERCENT_SERVER
    end

    # Normalizes a sampling value to a valid percentage in the range [0, 100].
    # Falls back to the server default when the value is missing or invalid.
    #
    # @param sampling_value [Numeric, nil] Raw value from settings
    # @return [Float] Valid sampling percentage between 0 and 100
    def normalize_sampling_percent(sampling_value)
      # Accept only numeric values that fall within 0–100 inclusive
      if !sampling_value.nil? && sampling_value.is_a?(Numeric) && sampling_value >= 0 && sampling_value <= 100
        return sampling_value.to_f
      end

      get_default_sampling_percent
    end

    # Reads the server sampling percentage from a runtime sampling config object.
    #
    # @param runtime_sampling_config [PlatformSamplingRates, nil] Nested config (e.g. sampling.usage)
    # @return [Float] Sampling percentage for the server runtime
    def get_runtime_sampling_percent(runtime_sampling_config)
      return get_default_sampling_percent if runtime_sampling_config.nil?

      normalize_sampling_percent(runtime_sampling_config.get_server)
    end

    # Reads the usage-stats sampling percentage for the server runtime from settings.
    #
    # @param settings [SettingsModel, nil] Parsed settings from the server
    # @return [Float] Configured usage-stats sampling percentage (0-100)
    def get_usage_stats_sampling_percent(settings)
      sampling = settings ? settings.get_sampling : nil
      usage_sampling = sampling ? sampling.get_usage : nil
      get_runtime_sampling_percent(usage_sampling)
    end

    # Reads the debug-event sampling percentage for the server runtime from settings.
    #
    # @param settings [SettingsModel, nil] Parsed settings from the server
    # @return [Float] Configured debug sampling percentage (0-100)
    def get_debug_event_sampling_percent(settings)
      sampling = settings ? settings.get_sampling : nil
      debug_sampling = sampling ? sampling.get_debug : nil
      get_runtime_sampling_percent(debug_sampling)
    end

    # Determines whether sampling should be evaluated before send.
    # Controlled by alwaysApplySampling.server; defaults to false.
    #
    # @param settings [SettingsModel, nil] Parsed settings from the server
    # @return [Boolean] true when a sampling check is required before sending
    def should_apply_sampling(settings)
      return Constants::INTERNAL_EVENTS_DEFAULT_ALWAYS_APPLY_SAMPLING if settings.nil?

      always_apply_sampling = settings.get_always_apply_sampling
      # Missing config or missing server flag → use default (do not sample)
      if always_apply_sampling.nil? || always_apply_sampling.get_server.nil?
        return Constants::INTERNAL_EVENTS_DEFAULT_ALWAYS_APPLY_SAMPLING
      end

      always_apply_sampling.get_server
    end

    # Evaluates whether an event qualifies under the configured sampling percentage.
    #
    # @param sampling_percent [Float] Configured sampling percentage (0-100)
    # @param random_value [Float] Random value in the range [0, 1)
    # @return [Boolean] true when the random draw falls within the sampling threshold
    def passes_sampling_percent(sampling_percent, random_value)
      # Map random [0, 1) to an integer percent bucket [0, 100]
      normalized_random_percent = (random_value * 101).floor
      normalized_random_percent <= sampling_percent
    end

    # Checks whether a debug error template key is in the sampled set.
    #
    # @param message_template_key [String] The msg_t value from the debug event
    # @return [Boolean] true when the key requires sampling before send
    def is_sampled_debug_error_template_key(message_template_key)
      SampledDebugErrorTemplateKeys.contains?(message_template_key)
    end
  end
end
