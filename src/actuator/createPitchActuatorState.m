function state = createPitchActuatorState(actuator, pitchAngle)
%CREATEPITCHACTUATORSTATE Pitch actuator at rest, ready for a simulation.
%   STATE = CREATEPITCHACTUATORSTATE(ACTUATOR) starts at the configured angle.
%   STATE = CREATEPITCHACTUATORSTATE(ACTUATOR, PITCHANGLE) starts at
%   PITCHANGLE (rad), for example the result of findSteadyPitchAngle.
%
%   STATE holds everything the actuator remembers from one step to the next:
%     pitchAngle - Actual blade pitch angle (rad).
%     pitchRate  - Actual pitch rate (rad/s), zero at the start.

arguments
    actuator (1,1) struct
    pitchAngle (1,1) double {mustBeReal, mustBeFinite} = actuator.initialPitchAngle
end

if pitchAngle < actuator.minPitchAngle || pitchAngle > actuator.maxPitchAngle
    error("fuzzyPitch:createPitchActuatorState:invalidPitchAngle", ...
        "The initial pitch angle of %.1f degrees must be between %.1f and %.1f degrees.", ...
        rad2deg(pitchAngle), rad2deg(actuator.minPitchAngle), rad2deg(actuator.maxPitchAngle));
end

state.pitchAngle = pitchAngle;
state.pitchRate = 0;
end
