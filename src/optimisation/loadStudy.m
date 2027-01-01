function study = loadStudy(name, options)
%LOADSTUDY Read the latest stored search of a given name.
%   STUDY = LOADSTUDY(NAME) returns the structure that saveStudy stored last in
%   results/optimisation/NAME.
%
%   Optional name-value input:
%     Folder - Used instead of results/optimisation.

arguments
    name (1,1) string
    options.Folder (1,1) string = fullfile( ...
        fileparts(fileparts(fileparts(mfilename('fullpath')))), "results", "optimisation")
end

files = dir(fullfile(options.Folder, name, name + "_*.mat"));
if isempty(files)
    error("fuzzyPitch:loadStudy:notFound", ...
        "There is no stored study called ""%s"". The scripts in " + ...
        "experiments/controller_optimisation create them.", name);
end
[~, latest] = max([files.datenum]);
content = load(fullfile(files(latest).folder, files(latest).name), "study");
study = content.study;
end
