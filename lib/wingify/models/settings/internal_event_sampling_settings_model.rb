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

# Holds the sampling percentage for a specific platform (e.g. server).
# Maps to the per-platform object inside sampling.usage or sampling.debug.
class PlatformSamplingRates
  def initialize(data)
    data ||= {}
    @server = data['server']
  end

  # @return [Numeric, nil] Sampling percentage for the server runtime
  def get_server
    @server
  end
end

# Groups sampling rates by event category: usage and debug.
# Maps to the top-level sampling object in the DaCDN settings.
class EventCategorySamplingRates
  def initialize(data)
    data ||= {}
    # Only build nested models when the category key is present
    @usage = data['usage'] ? PlatformSamplingRates.new(data['usage']) : nil
    @debug = data['debug'] ? PlatformSamplingRates.new(data['debug']) : nil
  end

  # @return [PlatformSamplingRates, nil]
  def get_usage
    @usage
  end

  # @return [PlatformSamplingRates, nil]
  def get_debug
    @debug
  end
end

# Controls whether sampling is enforced before sending an event.
# When server is false (the default), usage-stats and sampled debug events bypass sampling and are always sent.
class AlwaysApplySampling
  def initialize(data)
    data ||= {}
    @server = data['server']
  end

  # @return [Boolean, nil] Whether sampling must be applied on the server runtime
  def get_server
    @server
  end
end
