function [state, pitchRateCommandDeg] = updatePidController( ...
    config, state, rotorSpeed, referenceRotorSpeed, time)
%UPDATEPIDCONTROLLER Calculate one pitch-rate command from the rotor speed.
%   [STATE, PITCHRATECOMMANDDEG] = UPDATEPIDCONTROLLER(CONFIG, STATE,
%   ROTORSPEED, REFERENCEROTORSPEED, TIME) performs one controller step:
%
%     e = rotorSpeed - referenceRotorSpeed
%     P = Kp * e
%     I = previous I + Ki * e * (time - previous time)
%     D = Kd * filtered rate of change of e
%     command = P + I + D, limited to what the actuator can do
%
%   Inputs:
%     config              - Structure from pidConfig.
%     state               - Structure from createPidControllerState or the
%                           previous call.
%     rotorSpeed          - Measured rotor speed (rad/s).
%     referenceRotorSpeed - Rotor speed to hold (rad/s).
%     time                - Time of the measurement (s). It must increase from
%                           one call to the next.
%
%   Outputs:
%     state               - Updated memory, including every contribution.
%     pitchRateCommandDeg - Request for updatePitchActuator (deg/s). Positive
%                           values turn the blades towards feather.
%
%   All gains are positive, so a rotor that is too fast gives a positive
%   command, which reduces the torque of the wind.

arguments
    config (1,1) struct
    state (1,1) struct
    rotorSpeed (1,1) double {mustBeReal, mustBeFinite, mustBeNonnegative}
    referenceRotorSpeed (1,1) double {mustBeReal, mustBeFinite, mustBePositive}
    time (1,1) double {mustBeReal, mustBeFinite}
end

speedError = rotorSpeed - referenceRotorSpeed;

if isnan(state.speedError)
    % Nothing to compare with, and no time has passed since the start.
    timeStep = 0;
    speedErrorRate = 0;
    filteredErrorRate = state.filteredErrorRate;
else
    timeStep = findTimeStep(config, state, time);
    speedErrorRate = (speedError - state.speedError) / timeStep;

    % First-order lag. The share of the new value follows from the time step,
    % so the filter behaves the same at any sample time. Without a filter time,
    % the share is 1.
    newShare = 1 - exp(-timeStep / config.derivativeFilterTime);
    filteredErrorRate = state.filteredErrorRate + ...
        newShare * (speedErrorRate - state.filteredErrorRate);
end

proportionalDeg = config.gains.proportional * speedError;
derivativeDeg = config.gains.derivative * filteredErrorRate;
integralDeg = limitTo(state.integralDeg + config.gains.integral * speedError * timeStep, ...
    config.integralLimitDeg);
unlimitedCommandDeg = proportionalDeg + integralDeg + derivativeDeg;

% Anti-windup by conditional integration: beyond the output limit, a larger sum
% cannot move the blades faster. The integral may then only change in the
% direction that leads back from the limit.
integralChange = integralDeg - state.integralDeg;
isIntegralHeld = config.hasAntiWindup && ...
    abs(unlimitedCommandDeg) > config.outputLimitDeg && ...
    integralChange * unlimitedCommandDeg > 0;
if isIntegralHeld
    integralDeg = state.integralDeg;
    unlimitedCommandDeg = proportionalDeg + integralDeg + derivativeDeg;
end
pitchRateCommandDeg = limitTo(unlimitedCommandDeg, config.outputLimitDeg);

state.time = time;
state.speedError = speedError;
state.speedErrorRate = speedErrorRate;
state.filteredErrorRate = filteredErrorRate;
state.proportionalDeg = proportionalDeg;
state.integralDeg = integralDeg;
state.derivativeDeg = derivativeDeg;
state.unlimitedCommandDeg = unlimitedCommandDeg;
state.pitchRateCommandDeg = pitchRateCommandDeg;
state.isOutputLimited = pitchRateCommandDeg ~= unlimitedCommandDeg;
state.isIntegralHeld = isIntegralHeld;
end

function timeStep = findTimeStep(config, state, time)
%FINDTIMESTEP Time since the previous error was measured (s).
if isnan(state.time)
    timeStep = config.sampleTime; % the configuration supplied the error
    return
end
timeStep = time - state.time;
if timeStep <= 0
    error("fuzzyPitch:updatePidController:timeNotIncreasing", ...
        "The time must increase between updates, but it went from %g to %g s. " + ...
        "Use createPidControllerState to start a new simulation.", state.time, time);
end
end

function value = limitTo(value, limit)
%LIMITTO Keep a value between -limit and +limit.
value = min(max(value, -limit), limit);
end
