function comparison = loadComparison(item, configurations, options)
%LOADCOMPARISON Read the latest stored comparison of one wind situation.
%   COMPARISON = LOADCOMPARISON(ITEM, CONFIGURATIONS) returns what saveComparison stored
%   last for one element of comparisonConfig().cases. It stops with an error if the case
%   or comparisonConfig().configurations have changed since then, because results and
%   description would not belong together.
%
%   Optional name-value input:
%     Folder - Used instead of results/comparison.

arguments
    item (1,1) struct
    configurations (1,:) struct
    options.Folder (1,1) string = fullfile( ...
        fileparts(fileparts(fileparts(mfilename('fullpath')))), "results", "comparison")
end

files = dir(fullfile(options.Folder, item.experiment, item.name + "_*.mat"));
% Without this, steady_1 would also find the files of steady_18.
isMatch = ~cellfun(@isempty, regexp({files.name}, "^" + item.name + "_\d{8}_\d{6}(_\d+)?\.mat$"));
files = files(isMatch);
if isempty(files)
    error("fuzzyPitch:loadComparison:notFound", ...
        "There is no stored comparison for ""%s"". The scripts in " + ...
        "experiments/controller_comparison create them.", item.name);
end
[~, latest] = max([files.datenum]);
content = load(fullfile(files(latest).folder, files(latest).name), "comparison");
comparison = content.comparison;
if ~isequaln(comparison.item, item) || ...
        ~isequaln(comparison.settings.configurations, configurations)
    error("fuzzyPitch:loadComparison:outdated", ...
        "The stored comparison ""%s"" used other settings than comparisonConfig has now. " + ...
        "Run it again.", files(latest).name);
end
end
