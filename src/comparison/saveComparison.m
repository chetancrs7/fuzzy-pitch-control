function filePath = saveComparison(comparison, options)
%SAVECOMPARISON Store a comparison from runComparison.
%   FILEPATH = SAVECOMPARISON(COMPARISON) writes
%
%     results/comparison/EXPERIMENT/CASE_DATE_TIME.mat
%
%   with the variable comparison and returns the path. An existing file is never
%   replaced: a number is added when the name is taken.
%
%   Optional name-value input:
%     Folder - Used instead of results/comparison.

arguments
    comparison (1,1) struct
    options.Folder (1,1) string = fullfile( ...
        fileparts(fileparts(fileparts(mfilename('fullpath')))), "results", "comparison")
end

folder = fullfile(options.Folder, comparison.item.experiment);
if ~isfolder(folder)
    mkdir(folder);
end
baseName = comparison.item.name + "_" + string(comparison.metadata.createdAt, "yyyyMMdd_HHmmss");
filePath = fullfile(folder, baseName + ".mat");
number = 1;
while isfile(filePath)
    number = number + 1;
    filePath = fullfile(folder, baseName + "_" + number + ".mat");
end
save(filePath, "comparison");
end
