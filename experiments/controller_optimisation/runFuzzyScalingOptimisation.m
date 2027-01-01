% First step of the fuzzy tuning: search for better scaling constants.
%
% The three constants decide which speed error and which trend count as large, and
% how fast the strongest command is. Membership functions and rules stay the same.
%
% Output: results/optimisation/fuzzy_scaling, with every candidate. About 30 minutes.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

settings = optimisationConfig();
study = searchParameters("fuzzy_scaling", settings.searches.fuzzyScaling, settings);
files = saveStudy(study);
printStudy(study, files);
