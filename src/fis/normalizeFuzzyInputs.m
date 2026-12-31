function [speedErrorNorm, errorRateNorm] = normalizeFuzzyInputs(config, speedError, speedErrorRate)
%NORMALIZEFUZZYINPUTS Convert physical inputs to the range from -1 to 1.
%   [SPEEDERRORNORM, ERRORRATENORM] = NORMALIZEFUZZYINPUTS(CONFIG,
%   SPEEDERROR, SPEEDERRORRATE) divides each input by its scaling constant
%   and limits the result to the range of the fuzzy system.
%
%   Inputs:
%     config         - Structure from fuzzyConfig.
%     speedError     - Rotor speed minus rated rotor speed (rad/s), on the
%                      low-speed shaft. Positive means too fast.
%     speedErrorRate - Rate of change of SPEEDERROR (rad/s^2). Positive means
%                      that the error is rising.
%   Both can be numbers or arrays.
%
%   NaN and Inf are errors. Limiting them would hide a failed measurement.

arguments
    config (1,1) struct
    speedError double {mustBeReal, mustBeFinite}
    speedErrorRate double {mustBeReal, mustBeFinite}
end

scaling = config.scaling;
speedErrorNorm = divideAndClip(speedError, scaling.maxSpeedError, "maxSpeedError");
errorRateNorm = divideAndClip(speedErrorRate, scaling.maxSpeedErrorRate, "maxSpeedErrorRate");
end

function normalized = divideAndClip(value, limit, name)
%DIVIDEANDCLIP Divide by the limit and keep the result between -1 and 1.
if ~isscalar(limit) || ~isfinite(limit) || limit <= 0
    error("fuzzyPitch:normalizeFuzzyInputs:invalidScaling", ...
        "scaling.%s must be one finite number above zero.", name);
end
normalized = min(max(value / limit, -1), 1);
end
