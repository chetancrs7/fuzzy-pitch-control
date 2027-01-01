function validateSensorConfiguration(settings)
%VALIDATESENSORCONFIGURATION Stop when sensor settings make no sense.
%   VALIDATESENSORCONFIGURATION(SETTINGS) checks a structure in the format of
%   disturbanceConfig().sensor. The values of noise and filter do not matter
%   while they are switched off, so they are not checked then.

arguments
    settings (1,1) struct
end

requireFields(settings, ["noise", "bias", "filter"], "");
noise = settings.noise;
bias = settings.bias;
filter = settings.filter;

requireSwitch(noise, "noise");
if noise.isEnabled
    requireFields(noise, ["standardDeviation", "sampleTime", "seed"], "noise.");
    if ~(isNumber(noise.standardDeviation) && noise.standardDeviation >= 0)
        rejectValue("noise.standardDeviation must be one finite number of at least zero, in rad/s.");
    end
    if ~(isNumber(noise.sampleTime) && noise.sampleTime > 0)
        rejectValue("noise.sampleTime must be one finite number above zero, in seconds.");
    end
    if ~(isNumber(noise.seed) && noise.seed >= 0 && noise.seed < 2^32 && noise.seed == fix(noise.seed))
        rejectValue("noise.seed must be a whole number from 0 to 4294967295.");
    end
end

requireFields(bias, ["value", "startTime", "endTime"], "bias.");
if ~isNumber(bias.value)
    rejectValue("bias.value must be one finite number in rad/s. Use zero for no bias.");
end
if ~(isNumber(bias.startTime) && bias.startTime >= 0)
    rejectValue("bias.startTime must be one finite number of at least zero, in seconds.");
end
% Inf is allowed here. It means that the bias stays.
if ~(isnumeric(bias.endTime) && isscalar(bias.endTime) && bias.endTime > bias.startTime)
    rejectValue("bias.endTime must be later than bias.startTime. Use Inf for a bias that stays.");
end

requireSwitch(filter, "filter");
if filter.isEnabled
    requireFields(filter, "timeConstant", "filter.");
    if ~(isNumber(filter.timeConstant) && filter.timeConstant > 0)
        rejectValue("filter.timeConstant must be one finite number above zero, in seconds. " + ...
            "Set filter.isEnabled to false for no filter.");
    end
end
end

function requireSwitch(part, name)
%REQUIRESWITCH Check the field that switches one part on or off.
requireFields(part, "isEnabled", name + ".");
if ~(islogical(part.isEnabled) && isscalar(part.isEnabled))
    rejectValue("%s.isEnabled must be true or false.", name);
end
end

function isValid = isNumber(value)
%ISNUMBER True for one finite real number.
isValid = isnumeric(value) && isscalar(value) && isreal(value) && isfinite(value);
end

function requireFields(part, names, label)
%REQUIREFIELDS Report the first missing field.
missing = names(~isfield(part, names));
if ~isempty(missing)
    error("fuzzyPitch:validateSensorConfiguration:missingValue", ...
        "The sensor settings have no value for %s%s. Start from a copy of disturbanceConfig.", ...
        label, missing(1));
end
end

function rejectValue(message, varargin)
%REJECTVALUE Report a value that cannot be used.
error("fuzzyPitch:validateSensorConfiguration:invalidValue", ...
    "In the sensor settings, " + message, varargin{:});
end
