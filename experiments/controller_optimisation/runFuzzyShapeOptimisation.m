% Second step of the fuzzy tuning: search for better membership functions.
%
% It starts from the best scaling constants of runFuzzyScalingOptimisation, which
% must run first. Six numbers move the corners of all membership functions, see
% setMembershipShape. The number of functions and the nine rules stay the same.
%
% Output: results/optimisation/fuzzy_shape, with every candidate. About 20 minutes.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

settings = optimisationConfig();
scaling = loadStudy("fuzzy_scaling");
study = searchParameters("fuzzy_shape", settings.searches.fuzzyShape, settings, ...
    BaseConfig=scaling.best.config);
files = saveStudy(study);
printStudy(study, files);
