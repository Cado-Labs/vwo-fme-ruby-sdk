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

# Debug error template keys (msg_t) that are subject to sampling.
# Keys not listed here always send and bypass sampling.
class SampledDebugErrorTemplateKeys
  SAMPLED_KEYS = %w[
    EVENT_NOT_FOUND
    FEATURE_NOT_FOUND
    FEATURE_NOT_FOUND_WITH_ID
  ].freeze

  # Checks whether a debug error template key should be sampled before sending.
  #
  # @param message_template_key [String] The msg_t value from the debug event
  # @return [Boolean] true if the key is in the sampled set; false otherwise
  def self.contains?(message_template_key)
    !message_template_key.nil? && SAMPLED_KEYS.include?(message_template_key)
  end
end
