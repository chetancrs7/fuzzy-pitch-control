% Search for better PID parameters.
%
% The search changes the three gains and the derivative filter time. It rates each
% candidate in the seven tuning cases of optimisationConfig and never touches the
% validation cases. pidConfig stays as it is.
%
% Output: results/optimisation/pid, with every candidate. About 20 minutes.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

settings = optimisationConfig();
study = searchParameters("pid", settings.searches.pid, settings);
files = saveStudy(study);
printStudy(study, files);
