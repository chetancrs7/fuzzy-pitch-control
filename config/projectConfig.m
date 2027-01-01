function config = projectConfig()
%PROJECTCONFIG Project-wide settings used to initialise the repository.
%   CONFIG = PROJECTCONFIG() returns a structure that describes the project
%   itself: its name, current stage, folders and MATLAB product dependencies.
%
%   Physical parameters and controller settings do not belong here. They are in
%   turbineConfig, actuatorConfig, fuzzyConfig, pidConfig and simulationConfig.
%
%   Fields:
%     projectName   - Name shown to the user.
%     currentStage  - Milestone in progress. Update it in every milestone.
%     sourceFolders - Folders that startup adds to the MATLAB path.
%     outputFolders - Folders that startup creates when they are missing.
%     products      - MathWorks products that the project depends on.

config.projectName = "Fuzzy Logic-Based Wind Turbine Pitch Control System";
config.currentStage = "Milestone 09 - Experiments with wind and sensor disturbances";

% Folders are listed one by one so that a missing module is noticed and
% nothing reaches the path by accident. The experiments and tests folders are
% left out on purpose: experiment scripts will share file names, and only the
% first file with a given name on the path can be called.
config.sourceFolders = [ ...
    "config", ...
    "models", ...
    "src/fis", ...
    "src/controllers", ...
    "src/turbine", ...
    "src/actuator", ...
    "src/simulation", ...
    "src/experiments", ...
    "src/evaluation", ...
    "src/utilities"];

config.outputFolders = [ ...
    "data/processed", ...
    "results/figures", ...
    "results/tables", ...
    "results/simulations"];

config.products = [ ...
    describeProduct("Simulink", "simulink", "SIMULINK", "simulink", true), ...
    describeProduct("Fuzzy Logic Toolbox", "fuzzy", "Fuzzy_Toolbox", "mamfis", true), ...
    describeProduct("Control System Toolbox", "control", "Control_Toolbox", "pid", false)];
end

function product = describeProduct(name, folderName, licenseFeature, keyFunction, isRequired)
%DESCRIBEPRODUCT Describe one MathWorks product dependency.
%   FOLDERNAME is the toolbox folder name that VER accepts, LICENSEFEATURE is
%   the name that LICENSE accepts, and KEYFUNCTION is a function that the
%   project will rely on.

product.name = name;
product.folderName = folderName;
product.licenseFeature = licenseFeature;
product.keyFunction = keyFunction;
product.isRequired = isRequired;
end
