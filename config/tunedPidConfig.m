function [config, record] = tunedPidConfig()
%TUNEDPIDCONFIG PID settings found by the parameter search.
%   CONFIG = TUNEDPIDCONFIG() starts from pidConfig and replaces the three gains and
%   the derivative filter time. Everything else, including all limits, stays as in
%   pidConfig. pidConfig itself is unchanged and remains the default.
%   [CONFIG, RECORD] = TUNEDPIDCONFIG() also returns where the values come from:
%     study, seed, candidate - Search in results/optimisation with the best candidate.
%                              Its values were rounded to two digits afterwards.
%     parameters             - Original and tuned value of each parameter.
%     tuningScore, validationScore - Score of the original and the tuned settings.
%     check                  - The same for one unseen case. ControllerTuningTest
%                              repeats it to notice changes of the model.
%
%   Example:
%     experiment = createExperiment("sensor_noise", "pid", ControllerConfig=tunedPidConfig());
%
%   The values are the best ones that the search found for the goal and the winds of
%   optimisationConfig. They are not optimal in general. See
%   docs/controller_design/pid_optimisation.md.

record.study = "pid";
record.seed = 1;
record.candidate = 537;
record.parameters = struct( ...
    "name",     {"Kp", "Ki", "Kd", "FilterTime"}, ...
    "original", { 34,   1.8,  67,   0.1}, ...
    "tuned",    { 37,   1.9,  56,   0.26});
record.tuningScore = [0.7473 0.6496];
record.validationScore = [0.9154 0.7575];
record.check = struct("case", "noise_22", "scores", [1.4264 0.8762]);

config = pidConfig();
config.gains.proportional = record.parameters(1).tuned;   % deg/s per rad/s
config.gains.integral = record.parameters(2).tuned;       % deg/s per rad
config.gains.derivative = record.parameters(3).tuned;     % deg/s per rad/s^2
config.derivativeFilterTime = record.parameters(4).tuned; % s
end
