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

require_relative '../services/logger_service'
require_relative '../enums/log_level_enum'
require_relative '../utils/network_util'
require_relative '../services/batch_event_queue'
require_relative '../enums/event_enum'
require_relative '../utils/internal_events_sampling_util'
require_relative '../services/internal_events_sampling_service'

class DebuggerServiceUtil
  class << self
    def send_debugger_event(event_props)
      # Sampled keys: apply sampling only when alwaysApplySampling.server is true; others always send
      msg_t = event_props[:msg_t] || event_props['msg_t']
      is_sampled_debug_event = msg_t.is_a?(String) && InternalEventsSamplingUtil.is_sampled_debug_error_template_key(msg_t)

      # Resolve settings from the live SDK instance without a hard require (avoids circular load)
      settings = nil
      if defined?(Wingify) && Wingify.respond_to?(:instance)
        instance = Wingify.instance
        settings = instance.respond_to?(:settings) ? instance.settings : nil
      end

      # If msg_t is in the sampled set, drop the event when the sampling check fails
      if is_sampled_debug_event
        sampling_service = InternalEventsSamplingService.new
        return unless sampling_service.should_send_sampled_debug_event(settings)
      end

      # get base properties for the event
      properties = NetworkUtil.get_events_base_properties(EventEnum::DEBUGGER_EVENT)

      # get debugger event payload
      payload = NetworkUtil.get_debugger_event_payload(event_props)

      # send event
      if BatchEventsQueue.instance
        # add the payload to the batch events queue
        BatchEventsQueue.instance.enqueue(payload)
      else
        # Send the prepared payload via POST API request
        NetworkUtil.send_event(properties, payload)
      end
    end
  end
end