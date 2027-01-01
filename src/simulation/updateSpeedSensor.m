function state = updateSpeedSensor(settings, state, rotorSpeed, time, noise)
%UPDATESPEEDSENSOR Measure the rotor speed once.
%   STATE = UPDATESPEEDSENSOR(SETTINGS, STATE, ROTORSPEED, TIME, NOISE) performs
%   one measurement and smooths it:
%
%     measured = actual + bias + noise
%     filtered = alpha * measured + (1 - alpha) * previous filtered
%     alpha    = 1 - exp(-(time - previous time) / timeConstant)
%
%   Inputs:
%     settings   - Structure in the format of disturbanceConfig().sensor.
%     state      - Structure from createSpeedSensor or the previous call.
%     rotorSpeed - Actual rotor speed (rad/s).
%     time       - Time of the measurement (s). It must increase from one call to
%                  the next.
%     noise      - Random error of this measurement (rad/s).
%
%   Fields of STATE:
%     time               - Time of the measurement (s).
%     noise, bias        - Both errors (rad/s).
%     measuredRotorSpeed - What the sensor reports (rad/s).
%     filteredRotorSpeed - What the controller receives (rad/s). Without a
%                          filter, it equals the measured speed.
%     isFilterActive     - True when the filter is switched on.
%
%   The filter starts at the first measured value, as if the speed had been
%   constant before. alpha follows from the time step, so the filter behaves the
%   same at any sample time. NREL's report writes the same filter with the corner
%   frequency 1 / (2 * pi * timeConstant) (NREL/TP-500-38060, pp. 17-18).

bias = settings.bias;
state.noise = noise;
state.bias = bias.value * (time >= bias.startTime && time < bias.endTime);
state.measuredRotorSpeed = rotorSpeed + state.bias + state.noise;
if state.measuredRotorSpeed < 0
    error("fuzzyPitch:updateSpeedSensor:negativeMeasurement", ...
        "The sensor reports a negative rotor speed at %.4f s. Use a smaller bias or less noise.", time);
end

isFirstMeasurement = isnan(state.time);
if settings.filter.isEnabled && ~isFirstMeasurement
    timeStep = time - state.time;
    if timeStep <= 0
        error("fuzzyPitch:updateSpeedSensor:timeNotIncreasing", ...
            "The time must increase between measurements, but it went from %g to %g s.", ...
            state.time, time);
    end
    alpha = 1 - exp(-timeStep / settings.filter.timeConstant);
    state.filteredRotorSpeed = alpha * state.measuredRotorSpeed + ...
        (1 - alpha) * state.filteredRotorSpeed;
else
    state.filteredRotorSpeed = state.measuredRotorSpeed;
end
state.time = time;
end
