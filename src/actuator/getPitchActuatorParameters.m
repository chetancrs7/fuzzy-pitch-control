function actuator = getPitchActuatorParameters(config)
%GETPITCHACTUATORPARAMETERS Checked pitch actuator parameters in SI units.
%   ACTUATOR = GETPITCHACTUATORPARAMETERS() uses the values from actuatorConfig.
%   ACTUATOR = GETPITCHACTUATORPARAMETERS(CONFIG) uses a changed copy of them,
%   for example to study a slower actuator.
%
%   ACTUATOR has these fields:
%     minPitchAngle, maxPitchAngle - Range of the blade pitch angle (rad).
%     maxPitchRate      - Highest speed in both directions (rad/s).
%     timeConstant      - Response time of the pitch rate (s).
%     sampleTime        - Default time step (s).
%     initialPitchAngle - Default starting angle (rad).

arguments
    config (1,1) struct = actuatorConfig()
end

checkConfiguration(config);

actuator.minPitchAngle = deg2rad(config.reference.minPitchAngleDeg);
actuator.maxPitchAngle = deg2rad(config.reference.maxPitchAngleDeg);
actuator.maxPitchRate = deg2rad(config.reference.maxPitchRateDeg);
actuator.timeConstant = config.assumed.timeConstant;
actuator.sampleTime = config.simulation.sampleTime;
actuator.initialPitchAngle = deg2rad(config.simulation.initialPitchAngleDeg);
end

function checkConfiguration(config)
%CHECKCONFIGURATION Stop with a clear message when a value cannot be used.

expected.reference = ["minPitchAngleDeg", "maxPitchAngleDeg", "maxPitchRateDeg"];
expected.assumed = "timeConstant";
expected.simulation = ["sampleTime", "initialPitchAngleDeg"];

for group = string(fieldnames(expected)).'
    for name = expected.(group)
        if ~isfield(config, group) || ~isfield(config.(group), name)
            error("fuzzyPitch:getPitchActuatorParameters:missingParameter", ...
                "The actuator configuration has no value for %s.%s.", group, name);
        end
        value = config.(group).(name);
        if ~(isnumeric(value) && isreal(value) && isscalar(value) && isfinite(value))
            rejectValue("%s.%s must be one finite number.", group, name);
        end
    end
end

reference = config.reference;
if reference.minPitchAngleDeg >= reference.maxPitchAngleDeg
    rejectValue("reference.minPitchAngleDeg must be less than reference.maxPitchAngleDeg.");
end
if reference.maxPitchRateDeg <= 0
    rejectValue("reference.maxPitchRateDeg must be more than zero.");
end
if config.assumed.timeConstant < 0
    rejectValue("assumed.timeConstant must not be negative.");
end
if config.simulation.sampleTime <= 0
    rejectValue("simulation.sampleTime must be more than zero.");
end
initialAngle = config.simulation.initialPitchAngleDeg;
if initialAngle < reference.minPitchAngleDeg || initialAngle > reference.maxPitchAngleDeg
    rejectValue("simulation.initialPitchAngleDeg must be within the pitch angle limits.");
end
end

function rejectValue(message, varargin)
%REJECTVALUE Report a value that cannot be used.
error("fuzzyPitch:getPitchActuatorParameters:invalidParameter", message, varargin{:});
end
