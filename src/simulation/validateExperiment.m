function validateExperiment(experiment)
%VALIDATEEXPERIMENT Stop when an experiment cannot be simulated as described.
%   VALIDATEEXPERIMENT(EXPERIMENT) checks a structure from createExperiment. An
%   experiment may have been edited or loaded from a file, so simulateExperiment
%   checks it again. getTurbineParameters checks the turbine settings when the
%   simulation starts.
%
%   Files from before turbulence and sensor errors existed contain no settings for
%   them. Such an experiment is valid and has neither.

arguments
    experiment (1,1) struct
end

requireFields(experiment, ["name", "title", "wind", "duration", "timeStep", ...
    "referenceRotorSpeed", "initialRotorSpeed", "initialPitchAngle", ...
    "controllerType", "controllerConfig", "actuatorConfig", "turbineConfig"], "");
requireFields(experiment.wind, ["type", "windSpeeds", "startTime", "rampDuration"], "wind.");

% The name becomes a folder and a part of the file name.
name = experiment.name;
if ~(isstring(name) && isscalar(name) && isvarname(name))
    rejectValue("name must consist of letters, digits and underscores, and start with a letter.");
end

if ~any(strcmp(experiment.controllerType, ["fuzzy", "pid"]))
    rejectValue("controllerType must be ""fuzzy"" or ""pid"".");
end

for field = ["duration", "timeStep", "referenceRotorSpeed", "initialRotorSpeed"]
    if ~isNumber(experiment.(field)) || experiment.(field) <= 0
        rejectValue("%s must be one finite number above zero.", field);
    end
end
if experiment.timeStep > experiment.duration
    rejectValue("timeStep (%g s) must not be longer than duration (%g s).", ...
        experiment.timeStep, experiment.duration);
end
if ~isNumber(experiment.initialPitchAngle)
    rejectValue("initialPitchAngle must be one finite number in radians.");
end

% The parts of the simulation have their own checks. The limits of a controller
% must fit the actuator of this experiment, which may differ from the project.
wind = experiment.wind;
createWindProfile(wind.type, wind.windSpeeds, ...
    StartTime=wind.startTime, RampDuration=wind.rampDuration);
if isfield(wind, "turbulence")
    validateTurbulenceConfiguration(wind.turbulence);
end
if isfield(experiment, "sensor")
    validateSensorConfiguration(experiment.sensor);
end
getPitchActuatorParameters(experiment.actuatorConfig);
if experiment.controllerType == "pid"
    validatePidConfiguration(experiment.controllerConfig, experiment.actuatorConfig);
else
    validateFuzzyConfiguration(experiment.controllerConfig, experiment.actuatorConfig);
end
end

function isValid = isNumber(value)
%ISNUMBER True for one finite real number.
isValid = isnumeric(value) && isscalar(value) && isreal(value) && isfinite(value);
end

function requireFields(structure, names, label)
%REQUIREFIELDS Report the first missing field.
missing = names(~isfield(structure, names));
if ~isempty(missing)
    error("fuzzyPitch:validateExperiment:missingValue", ...
        "The experiment has no value for %s%s. Use createExperiment to build it.", ...
        label, missing(1));
end
end

function rejectValue(message, varargin)
%REJECTVALUE Report a value that cannot be used.
error("fuzzyPitch:validateExperiment:invalidValue", "In this experiment, " + message, varargin{:});
end
