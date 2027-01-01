function files = saveStudy(study, options)
%SAVESTUDY Store a finished search with all its candidates.
%   FILES = SAVESTUDY(STUDY) writes two files and returns their paths:
%     FILES.data    - results/optimisation/NAME/NAME_DATE_TIME.mat with the
%                     variable study from searchParameters. It contains the original
%                     and the best configuration, all candidates with all measures,
%                     the tuning cases with their seeds, and the code version.
%     FILES.history - The same name with "_history.csv": one line per candidate.
%   An existing file is never replaced: a number is added when the name is taken.
%
%   Optional name-value input:
%     Folder - Used instead of results/optimisation.

arguments
    study (1,1) struct
    options.Folder (1,1) string = fullfile( ...
        fileparts(fileparts(fileparts(mfilename('fullpath')))), "results", "optimisation")
end

folder = fullfile(options.Folder, study.name);
if ~isfolder(folder)
    mkdir(folder);
end
baseName = study.name + "_" + string(study.metadata.createdAt, "yyyyMMdd_HHmmss");
name = baseName;
number = 1;
while isfile(fullfile(folder, name + ".mat"))
    number = number + 1;
    name = baseName + "_" + number;
end

files.data = fullfile(folder, name + ".mat");
files.history = fullfile(folder, name + "_history.csv");
save(files.data, "study");
writetable(study.history, files.history);
end
