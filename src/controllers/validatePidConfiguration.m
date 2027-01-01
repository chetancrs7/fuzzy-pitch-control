function validatePidConfiguration(config, actuatorSettings)
%VALIDATEPIDCONFIGURATION Stop when a PID design value cannot be used.
%   VALIDATEPIDCONFIGURATION(CONFIG) checks a structure in the format of
%   pidConfig and returns nothing. createPidController calls it once, so the
%   controller does not repeat the checks at every simulation step.
%   VALIDATEPIDCONFIGURATION(CONFIG, ACTUATORSETTINGS) compares the limits with
%   a changed copy of actuatorConfig.
%
%   It checks that
%     - no value is missing,
%     - no gain is negative, which would reverse the reaction of the blades,
%     - the limits are positive, and the output limit does not exceed the
%       highest pitch rate of the actuator, and
%     - the starting values fit the limits.

arguments
    config (1,1) struct
    actuatorSettings (1,1) struct = actuatorConfig()
end

requireFields(config, ["gains", "gainStatus", "derivativeFilterTime", "outputLimitDeg", ...
    "integralLimitDeg", "hasAntiWindup", "sampleTime", "initial"], "config");
requireFields(config.gains, ["proportional", "integral", "derivative"], "gains");
requireFields(config.initial, ["integralDeg", "speedError"], "initial");

for name = ["proportional", "integral", "derivative"]
    if ~isNumber(config.gains.(name)) || ~isfinite(config.gains.(name)) || config.gains.(name) < 0
        rejectValue("gains.%s must be a finite number that is not negative.", name);
    end
end
if ~(isstring(config.gainStatus) && isscalar(config.gainStatus) && ...
        ismember(config.gainStatus, ["initial", "tuned", "validated"]))
    rejectValue("gainStatus must be ""initial"", ""tuned"" or ""validated"".");
end

filterTime = config.derivativeFilterTime;
if ~isNumber(filterTime) || ~isfinite(filterTime) || filterTime < 0
    rejectValue("derivativeFilterTime must be a finite number that is not negative.");
end
if ~isNumber(config.sampleTime) || ~isfinite(config.sampleTime) || config.sampleTime <= 0
    rejectValue("sampleTime must be a finite number above zero.");
end

% A higher limit than the one of the actuator would hide from the anti-windup
% logic that the blades cannot follow.
highestPitchRateDeg = actuatorSettings.reference.maxPitchRateDeg;
if ~isNumber(config.outputLimitDeg) || ...
        ~(config.outputLimitDeg > 0 && config.outputLimitDeg <= highestPitchRateDeg)
    rejectValue("outputLimitDeg must be above zero and at most %g deg/s, " + ...
        "the highest pitch rate of the actuator.", highestPitchRateDeg);
end
if ~isNumber(config.integralLimitDeg) || ~(config.integralLimitDeg > 0)
    rejectValue("integralLimitDeg must be above zero. Use Inf for no limit.");
end
if ~(islogical(config.hasAntiWindup) && isscalar(config.hasAntiWindup))
    rejectValue("hasAntiWindup must be true or false.");
end

initial = config.initial;
if ~isNumber(initial.integralDeg) || ~(abs(initial.integralDeg) <= config.integralLimitDeg) || ...
        ~isfinite(initial.integralDeg)
    rejectValue("initial.integralDeg must be a finite number within integralLimitDeg.");
end
if ~isNumber(initial.speedError) || isinf(initial.speedError)
    rejectValue("initial.speedError must be a finite number, or NaN for no earlier measurement.");
end
end

function isValid = isNumber(value)
%ISNUMBER True for one real number. NaN and Inf are accepted here.
isValid = isnumeric(value) && isreal(value) && isscalar(value);
end

function requireFields(structure, names, label)
%REQUIREFIELDS Report the first missing field.
for name = names
    if ~isstruct(structure) || ~isfield(structure, name)
        error("fuzzyPitch:validatePidConfiguration:missingValue", ...
            "The PID configuration has no value for %s.%s.", label, name);
    end
end
end

function rejectValue(message, varargin)
%REJECTVALUE Report a value that cannot be used.
error("fuzzyPitch:validatePidConfiguration:invalidValue", message, varargin{:});
end
