function summary = runTurbulentWindExperiment()
%RUNTURBULENTWINDEXPERIMENT Experiment B: ten minutes of turbulent wind.
%   The measurement is exact, so every movement is caused by the wind.
%   Both controllers are simulated. The function prints what happened, stores the
%   data and the figures, and returns the table of runExperiments.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

summary = runExperiments("turbulent_wind");
end
