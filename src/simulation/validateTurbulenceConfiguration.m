function validateTurbulenceConfiguration(settings)
%VALIDATETURBULENCECONFIGURATION Stop when turbulence settings make no sense.
%   VALIDATETURBULENCECONFIGURATION(SETTINGS) checks a structure in the format of
%   disturbanceConfig().turbulence. The other values do not matter while the
%   turbulence is switched off, so they are not checked then.

arguments
    settings (1,1) struct
end

requireFields(settings, "isEnabled");
if ~isSwitch(settings.isEnabled)
    rejectValue("isEnabled must be true or false.");
end
if ~settings.isEnabled
    return
end

requireFields(settings, ["intensity", "lengthScale", "isRotorAveraged", ...
    "coherenceDecrement", "sampleTime", "seed"]);
for field = ["intensity", "lengthScale", "coherenceDecrement", "sampleTime"]
    value = settings.(field);
    if ~(isNumber(value) && value > 0)
        rejectValue("%s must be one finite number above zero.", field);
    end
end
if settings.intensity >= 1
    rejectValue("intensity is a share of the mean wind speed and must be below 1. Use 0.1 for 10 %%.");
end
if ~isSwitch(settings.isRotorAveraged)
    rejectValue("isRotorAveraged must be true or false.");
end
if ~(isNumber(settings.seed) && settings.seed >= 0 && settings.seed < 2^32 && ...
        settings.seed == fix(settings.seed))
    rejectValue("seed must be a whole number from 0 to 4294967295.");
end
end

function isValid = isSwitch(value)
%ISSWITCH True for one logical value.
isValid = islogical(value) && isscalar(value);
end

function isValid = isNumber(value)
%ISNUMBER True for one finite real number.
isValid = isnumeric(value) && isscalar(value) && isreal(value) && isfinite(value);
end

function requireFields(settings, names)
%REQUIREFIELDS Report the first missing field.
missing = names(~isfield(settings, names));
if ~isempty(missing)
    error("fuzzyPitch:validateTurbulenceConfiguration:missingValue", ...
        "The turbulence settings have no value for %s. Start from a copy of disturbanceConfig.", ...
        missing(1));
end
end

function rejectValue(message, varargin)
%REJECTVALUE Report a value that cannot be used.
error("fuzzyPitch:validateTurbulenceConfiguration:invalidValue", ...
    "In the turbulence settings, " + message, varargin{:});
end
