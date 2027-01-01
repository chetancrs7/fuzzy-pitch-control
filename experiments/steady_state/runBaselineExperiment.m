function summary = runBaselineExperiment()
%RUNBASELINEEXPERIMENT Experiment A: constant wind and exact measurement.
%   The other experiments change one thing in this situation. The rotor starts 5 %
%   too fast, so that the controllers have something to correct.
%   Both controllers are simulated. The function prints what happened, stores the
%   data and the figures, and returns the table of runExperiments.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

summary = runExperiments("baseline");
end
