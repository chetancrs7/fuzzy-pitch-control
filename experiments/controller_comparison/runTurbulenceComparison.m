% How do the controllers compare in turbulent wind?
%
% Experiment E of comparisonConfig: ten minutes at two mean wind speeds, each with 20
% seeds and all four configurations. That is 160 simulations.
% Output: results/comparison, one file per case. About an hour.
% runComparisonReport creates the tables and figures from the stored files.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

runComparisonCases("turbulent_wind");
