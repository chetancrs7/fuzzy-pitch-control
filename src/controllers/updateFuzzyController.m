function [state, pitchRateCommandDeg] = updateFuzzyController( ...
    config, fis, state, rotorSpeed, referenceRotorSpeed, time)
%UPDATEFUZZYCONTROLLER Calculate one pitch-rate command from the rotor speed.
%   [STATE, PITCHRATECOMMANDDEG] = UPDATEFUZZYCONTROLLER(CONFIG, FIS, STATE,
%   ROTORSPEED, REFERENCEROTORSPEED, TIME) performs one controller step:
%
%     1. error      e = rotorSpeed - referenceRotorSpeed
%     2. error rate   = (e - previous e) / (time - previous time)
%     3. normalise both, evaluate the fuzzy system, scale its output
%
%   Inputs:
%     config              - Structure from fuzzyConfig.
%     fis                 - Fuzzy system from createPitchFIS(CONFIG).
%     state               - Structure from createFuzzyControllerState or the
%                           previous call.
%     rotorSpeed          - Measured rotor speed (rad/s).
%     referenceRotorSpeed - Rotor speed to hold (rad/s).
%     time                - Time of the measurement (s). It must increase from
%                           one call to the next.
%
%   Outputs:
%     state               - Updated memory, including every value calculated.
%     pitchRateCommandDeg - Request for updatePitchActuator (deg/s). Positive
%                           values turn the blades towards feather.
%
%   The first call has no earlier error to compare with, so it uses an error
%   rate of zero.

arguments
    config (1,1) struct
    fis (1,1)
    state (1,1) struct
    rotorSpeed (1,1) double {mustBeReal, mustBeFinite, mustBeNonnegative}
    referenceRotorSpeed (1,1) double {mustBeReal, mustBeFinite, mustBePositive}
    time (1,1) double {mustBeReal, mustBeFinite}
end

speedError = rotorSpeed - referenceRotorSpeed;

isFirstUpdate = isnan(state.time);
if isFirstUpdate
    speedErrorRate = 0;
else
    timeStep = time - state.time;
    if timeStep <= 0
        error("fuzzyPitch:updateFuzzyController:timeNotIncreasing", ...
            "The time must increase between updates, but it went from %g to %g s. " + ...
            "Use createFuzzyControllerState to start a new simulation.", state.time, time);
    end
    speedErrorRate = (speedError - state.speedError) / timeStep;
end

[speedErrorNorm, errorRateNorm] = normalizeFuzzyInputs(config, speedError, speedErrorRate);
pitchRateCommandNorm = evalfis(fis, [speedErrorNorm, errorRateNorm]);
pitchRateCommandDeg = scalePitchRateOutput(config, pitchRateCommandNorm);

state.time = time;
state.speedError = speedError;
state.speedErrorRate = speedErrorRate;
state.speedErrorNorm = speedErrorNorm;
state.errorRateNorm = errorRateNorm;
state.pitchRateCommandNorm = pitchRateCommandNorm;
state.pitchRateCommandDeg = pitchRateCommandDeg;
end
