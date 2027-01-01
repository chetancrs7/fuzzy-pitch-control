function summary = runCombinedExperiment()
%RUNCOMBINEDEXPERIMENT Experiment G: turbulence, noise and bias together.
%   The wind is the one of experiment B, the noise the one of experiment C and the
%   bias the one of experiment D, but for the whole time.
%   Both controllers are simulated. The function prints what happened, stores the
%   data and the figures, and returns the table of runExperiments.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

summary = runExperiments("combined_disturbances");
end
