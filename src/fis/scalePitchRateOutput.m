function pitchRateCommandDeg = scalePitchRateOutput(config, pitchRateCommandNorm)
%SCALEPITCHRATEOUTPUT Convert the fuzzy output to a pitch rate in deg/s.
%   PITCHRATECOMMANDDEG = SCALEPITCHRATEOUTPUT(CONFIG, PITCHRATECOMMANDNORM)
%   multiplies the normalised output by the configured scale.
%
%   Inputs:
%     config               - Structure from fuzzyConfig.
%     pitchRateCommandNorm - Output of the fuzzy system, from -1 to 1.
%
%   PITCHRATECOMMANDDEG (deg/s) is the request that updatePitchActuator
%   accepts. Positive values turn the blades towards feather. This function
%   applies no limits and no lag, because they belong to the actuator.

arguments
    config (1,1) struct
    pitchRateCommandNorm double {mustBeReal, mustBeFinite, mustBeBetween(pitchRateCommandNorm, -1, 1)}
end

scale = config.scaling.pitchRateScaleDeg;
if ~isscalar(scale) || ~isfinite(scale) || scale <= 0
    error("fuzzyPitch:scalePitchRateOutput:invalidScaling", ...
        "scaling.pitchRateScaleDeg must be one finite number above zero.");
end
pitchRateCommandDeg = pitchRateCommandNorm * scale;
end
