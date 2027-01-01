function [config, record] = tunedFuzzyConfig()
%TUNEDFUZZYCONFIG Fuzzy settings found by the parameter search.
%   CONFIG = TUNEDFUZZYCONFIG() starts from fuzzyConfig and replaces the three scaling
%   constants and the positions of the membership functions. The nine rules, the
%   number of functions and the inference methods stay as in fuzzyConfig.
%   fuzzyConfig itself is unchanged and remains the default.
%   [CONFIG, RECORD] = TUNEDFUZZYCONFIG() also returns where the values come from:
%     study, seed, candidate - The two searches in results/optimisation with their
%                              best candidates. The values were rounded afterwards.
%     parameters             - Original and tuned value of each parameter.
%     tuningScore, validationScore - Score of the original and the tuned settings.
%     check                  - The same for one unseen case. ControllerTuningTest
%                              repeats it to notice changes of the model.
%
%   Example:
%     experiment = createExperiment("sensor_noise", "fuzzy", ControllerConfig=tunedFuzzyConfig());
%
%   The values are the best ones that the searches found for the goal and the winds
%   of optimisationConfig. They are not optimal in general. See
%   docs/controller_design/fuzzy_optimisation.md.

original = fuzzyConfig();
record.study = ["fuzzy_scaling", "fuzzy_shape"];
record.seed = [1 1];
record.candidate = [95 115];
record.parameters = struct( ...
    "name", {"MaxSpeedError", "MaxErrorRate", "PitchRateScale", "ErrorZeroWidth", ...
    "ErrorOuterStart", "RateZeroWidth", "RateOuterStart", "SlowPosition", "FastPosition"}, ...
    "original", {original.scaling.maxSpeedError, 0.05, 8, 0.6, 0, 0.6, 0, 0.4, 0.8}, ...
    "tuned", {0.0381, 0.014, 3.1, 0.31, 0, 0.66, 0.01, 0.11, 0.89});
record.tuningScore = [1.0260 0.7484];
record.validationScore = [1.2324 1.1238];
record.check = struct("case", "noise_22", "scores", [1.5446 0.6895]);

config = original;
config.scaling.maxSpeedError = record.parameters(1).tuned;     % rad/s, 3 % of rated speed
config.scaling.maxSpeedErrorRate = record.parameters(2).tuned; % rad/s^2
config.scaling.pitchRateScaleDeg = record.parameters(3).tuned; % deg/s

% setMembershipShape explains these numbers.
shape.errorZeroWidth = record.parameters(4).tuned;
shape.errorOuterStart = record.parameters(5).tuned;
shape.rateZeroWidth = record.parameters(6).tuned;
shape.rateOuterStart = record.parameters(7).tuned;
shape.slowPosition = record.parameters(8).tuned;
shape.fastPosition = record.parameters(9).tuned;
config = setMembershipShape(config, shape);
end
