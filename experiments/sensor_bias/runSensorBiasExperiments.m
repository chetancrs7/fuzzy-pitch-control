function summary = runSensorBiasExperiments()
%RUNSENSORBIASEXPERIMENTS Experiments D and E: constant measurement error.
%   The sensor reports 1 % too much in experiment D and 1 % too little in
%   experiment E, each for one minute.
%   Both controllers are simulated. The function prints what happened, stores the
%   data and the figures, and returns the table of runExperiments.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

summary = runExperiments(["positive_bias", "negative_bias"]);
end
