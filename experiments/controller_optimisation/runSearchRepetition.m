% Does a search with other random candidates end at a similar result?
%
% Repeats the PID search and the fuzzy scaling search with another search seed. The
% wind, the noise and the goal stay the same. If both searches end at about the same
% score, the result does not depend on lucky candidates.
%
% Output: results/optimisation/pid_seed2 and fuzzy_scaling_seed2. About 35 minutes.
% Set searchNames before running to repeat only some of them.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

if ~exist("searchNames", "var")
    searchNames = ["pid", "fuzzyScaling"];
end
studyNames = struct("pid", "pid_seed2", "fuzzyScaling", "fuzzy_scaling_seed2");
settings = optimisationConfig();
for searchName = searchNames
    search = settings.searches.(searchName);
    search.seed = 2;
    study = searchParameters(studyNames.(searchName), search, settings);
    files = saveStudy(study);
    printStudy(study, files);
end
