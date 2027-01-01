% How do the controllers compare with a noisy speed sensor?
%
% Experiment F of comparisonConfig: weak noise, strong noise, and strong noise with a
% filter, each with 20 seeds and all four configurations. That is 240 simulations.
% Output: results/comparison, one file per case. About 15 minutes.
% runComparisonReport creates the tables and figures from the stored files.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

runComparisonCases("sensor_noise");
