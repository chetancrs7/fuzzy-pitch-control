function [state, status] = updatePitchActuator(actuator, state, requestedPitchRateDeg, timeStep)
%UPDATEPITCHACTUATOR Move the blades for one time step.
%   [STATE, STATUS] = UPDATEPITCHACTUATOR(ACTUATOR, STATE,
%   REQUESTEDPITCHRATEDEG) advances the actuator by its sample time.
%   UPDATEPITCHACTUATOR(..., TIMESTEP) uses another time step.
%
%   Inputs:
%     actuator - Structure from getPitchActuatorParameters.
%     state    - Structure from createPitchActuatorState or an earlier call.
%     requestedPitchRateDeg - Pitch rate that the controller asks for (deg/s).
%                A positive value turns the blades towards feather, so that
%                they catch less wind. The value is held during the step.
%     timeStep - (s)
%
%   Outputs:
%     state  - Pitch angle (rad) and pitch rate (rad/s) after the step. The
%              turbine model accepts state.pitchAngle without conversion.
%     status - isRateLimited is true when the request exceeds the highest
%              pitch rate. isAngleLimited is true when an angle limit
%              stopped the blades during this step.
%
%   The request is limited first and then followed with a first-order lag:
%
%     d(pitchRate)/dt  = (permittedPitchRate - pitchRate) / timeConstant
%     d(pitchAngle)/dt = pitchRate
%
%   A request that would move the blades beyond an angle limit leaves them at
%   the limit with zero pitch rate. Nothing builds up in the meantime, so a
%   request in the other direction takes effect in the next step.

arguments
    actuator (1,1) struct
    state (1,1) struct
    requestedPitchRateDeg (1,1) double {mustBeReal, mustBeFinite}
    timeStep (1,1) double {mustBeReal, mustBeFinite, mustBePositive} = actuator.sampleTime
end

requestedPitchRate = deg2rad(requestedPitchRateDeg);
permittedPitchRate = min(max(requestedPitchRate, -actuator.maxPitchRate), actuator.maxPitchRate);

% The request is constant during the step, so both equations have an exact
% solution. Unlike a simple Euler step, it stays correct for any time step.
remainingShare = exp(-timeStep / actuator.timeConstant);
rateDifference = state.pitchRate - permittedPitchRate;
pitchRate = permittedPitchRate + rateDifference * remainingShare;
freePitchAngle = state.pitchAngle + permittedPitchRate * timeStep + ...
    rateDifference * actuator.timeConstant * (1 - remainingShare);

pitchAngle = min(max(freePitchAngle, actuator.minPitchAngle), actuator.maxPitchAngle);
status.isRateLimited = requestedPitchRate ~= permittedPitchRate;
status.isAngleLimited = pitchAngle ~= freePitchAngle;
if status.isAngleLimited
    pitchRate = 0;
end

state.pitchAngle = pitchAngle;
state.pitchRate = pitchRate;
end
