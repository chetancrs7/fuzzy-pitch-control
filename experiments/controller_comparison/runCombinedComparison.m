% How do the controllers compare when everything happens at once?
%
% Experiment H of comparisonConfig: turbulence, strong noise and a wrong sensor for ten
% minutes, with 20 seeds and all four configurations. That is 80 simulations.
% Output: results/comparison, one file per case. About half an hour.
% runComparisonReport creates the tables and figures from the stored files.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

runComparisonCases("combined_disturbances");
