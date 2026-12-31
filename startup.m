function projectInfo = startup()
%STARTUP Prepare the current MATLAB session for this project.
%   STARTUP adds the project's source folders to the MATLAB path, creates any
%   missing output folders and reports missing MathWorks products.
%
%   PROJECTINFO = STARTUP() also returns a structure with these fields:
%     config         - Project settings from projectConfig.
%     projectRoot    - Absolute path of the project folder.
%     missingFolders - Source folders that should exist but do not.
%     createdFolders - Output folders created by this call.
%     environment    - Product availability from checkEnvironment.
%
%   The path changes last only for the current session because SAVEPATH is
%   never called. Running STARTUP more than once is safe.
%
%   MATLAB also runs this file by itself when it is started in this folder.

% The location of this file defines the project root, so the project works
% wherever it is cloned and whatever the current folder is.
projectRoot = string(fileparts(mfilename('fullpath')));

configFolder = fullfile(projectRoot, "config");
if ~isfile(fullfile(configFolder, "projectConfig.m"))
    error("fuzzyPitch:startup:missingConfig", ...
        "Cannot find projectConfig.m in %s. Restore the config folder from Git.", ...
        configFolder);
end
addpath(configFolder);
config = projectConfig();

missingFolders = addSourceFolders(projectRoot, config.sourceFolders);
createdFolders = createOutputFolders(projectRoot, config.outputFolders);

if isempty(which("checkEnvironment"))
    error("fuzzyPitch:startup:missingUtilities", ...
        "Cannot find checkEnvironment.m in %s. Restore the src folder from Git.", ...
        fullfile(projectRoot, "src", "utilities"));
end
environment = checkEnvironment(config.products);

fprintf("\n%s\n", config.projectName);
fprintf("Session initialised from %s\n", projectRoot);
fprintf("Source folders on the path: %d of %d\n", ...
    numel(config.sourceFolders) - numel(missingFolders), numel(config.sourceFolders));
if ~isempty(createdFolders)
    fprintf("Output folders created: %s\n", join(createdFolders, ", "));
end
printMissingProducts(environment);

% Assign the output only on request, so that typing "startup" without a
% semicolon does not print the whole structure.
if nargout > 0
    projectInfo.config = config;
    projectInfo.projectRoot = projectRoot;
    projectInfo.missingFolders = missingFolders;
    projectInfo.createdFolders = createdFolders;
    projectInfo.environment = environment;
end
end

function missingFolders = addSourceFolders(projectRoot, sourceFolders)
%ADDSOURCEFOLDERS Add existing source folders to the path, warn about others.

folderPaths = fullfile(projectRoot, sourceFolders);
folderExists = isfolder(folderPaths);
missingFolders = sourceFolders(~folderExists);

for folder = missingFolders
    warning("fuzzyPitch:startup:missingFolder", ...
        "Source folder ""%s"" is missing and was not added to the path.", folder);
end

existingPaths = cellstr(folderPaths(folderExists));
addpath(existingPaths{:});
end

function createdFolders = createOutputFolders(projectRoot, outputFolders)
%CREATEOUTPUTFOLDERS Create the output folders that do not exist yet.

createdFolders = outputFolders(~isfolder(fullfile(projectRoot, outputFolders)));

for folder = createdFolders
    [wasCreated, reason] = mkdir(fullfile(projectRoot, folder));
    if ~wasCreated
        error("fuzzyPitch:startup:cannotCreateFolder", ...
            "Cannot create output folder ""%s"": %s", folder, reason);
    end
end
end

function printMissingProducts(environment)
%PRINTMISSINGPRODUCTS List every product that this MATLAB cannot use.

missingProducts = environment.products(~environment.products.IsAvailable, :);
if isempty(missingProducts)
    fprintf("MATLAB %s: all project products are available.\n", environment.matlabRelease);
    return
end

fprintf("MATLAB %s: some project products are unavailable.\n", environment.matlabRelease);
for row = 1:height(missingProducts)
    if missingProducts.IsRequired(row)
        importance = "required by later milestones";
    else
        importance = "optional";
    end
    fprintf("  %s (%s): %s\n", ...
        missingProducts.Name(row), importance, missingProducts.Status(row));
end
end
