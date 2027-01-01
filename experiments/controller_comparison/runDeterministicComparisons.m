% How do the controllers compare when nothing is random?
%
% Experiments A to D and G of comparisonConfig: constant wind, sudden and gradual wind
% changes in both directions, and a sensor that is constantly wrong. One simulation per
% case and configuration is enough, because a repetition gives exactly the same result.
% Output: results/comparison, one file per case. About four minutes.
% runComparisonReport creates the tables and figures from the stored files.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

runComparisonCases(["steady_wind", "wind_step", "wind_ramp", "wind_decrease", "sensor_bias"]);
