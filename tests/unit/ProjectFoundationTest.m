classdef ProjectFoundationTest < matlab.unittest.TestCase
    %PROJECTFOUNDATIONTEST Check the repository layout and initialisation.
    %   These tests cover project setup only. They say nothing about turbine
    %   physics or controller behaviour, which do not exist yet.

    properties (Constant)
        ProjectRoot = string(fileparts(fileparts(fileparts(mfilename('fullpath')))))
    end

    methods (TestMethodSetup)
        function isolateSession(testCase)
            % Restore the path and current folder after every test.
            originalPath = path;
            originalFolder = pwd;
            testCase.addTeardown(@() path(originalPath));
            testCase.addTeardown(@() cd(originalFolder));
            cd(testCase.ProjectRoot);

            % MATLAB runs startup.m by itself when it is launched in the
            % project folder. Remove what it added, so that every test starts
            % from an uninitialised session.
            folders = currentPathFolders();
            isProjectFolder = startsWith(folders, ...
                fullfile(testCase.ProjectRoot, ["config", "models", "src"]));
            if any(isProjectFolder)
                projectFolders = cellstr(folders(isProjectFolder));
                rmpath(projectFolders{:});
            end
            testCase.assertEmpty(which("checkEnvironment"));
        end
    end

    methods (Test)
        function requiredFilesAndFoldersExist(testCase)
            requiredFiles = ["README.md", "main.m", "startup.m", ".gitignore", ...
                "config/projectConfig.m", ...
                "docs/architecture/system_architecture.md", ...
                "docs/engineering/project_requirements.md", ...
                "docs/engineering/assumptions.md", ...
                "docs/engineering/development_guidelines.md"];
            requiredFolders = ["data/raw", "models", ...
                "experiments/steady_state", "experiments/wind_disturbances", ...
                "experiments/turbulent_wind", "experiments/sensor_noise", ...
                "experiments/sensitivity", ...
                "tests/unit", "tests/integration", "tests/validation", ...
                "reports/technical_report", "reports/experiment_reports", ...
                "reports/presentation", ...
                "docs/controller_design", "docs/validation"];

            missingFiles = requiredFiles(~isfile(requiredFiles));
            missingFolders = requiredFolders(~isfolder(requiredFolders));
            testCase.verifyEmpty(missingFiles);
            testCase.verifyEmpty(missingFolders);
        end

        function startupAddsEverySourceFolder(testCase)
            [~, info] = evalc("startup()");

            expected = fullfile(testCase.ProjectRoot, info.config.sourceFolders);
            testCase.verifyEmpty(info.missingFolders);
            testCase.verifyTrue(all(ismember(expected, currentPathFolders())));
        end

        function startupLeavesOtherPathFoldersAlone(testCase)
            foldersBefore = currentPathFolders();
            evalc("startup()");
            testCase.verifyTrue(all(ismember(foldersBefore, currentPathFolders())));
        end

        function startupCanRunTwice(testCase)
            evalc("startup()");
            pathAfterFirstRun = path;
            [~, info] = evalc("startup()");
            testCase.verifyEqual(path, pathAfterFirstRun);
            testCase.verifyEmpty(info.createdFolders);
        end

        function startupFollowsTheProjectToANewLocation(testCase)
            % A partial copy proves that the root is found dynamically, that
            % output folders are created and that missing modules are reported,
            % without touching the real project folders.
            copyRoot = testCase.makePartialCopy();
            cd(copyRoot);
            warningState = warning("off", "fuzzyPitch:startup:missingFolder");
            testCase.addTeardown(@() warning(warningState));

            [~, info] = evalc("startup()");

            testCase.verifyEqual(info.projectRoot, string(pwd));
            testCase.verifyEqual(info.createdFolders, info.config.outputFolders);
            testCase.verifyTrue(all(isfolder(info.config.outputFolders)));
            testCase.verifyTrue(ismember("src/turbine", info.missingFolders));
            testCase.verifyFalse(ismember("src/utilities", info.missingFolders));
        end

        function startupWarnsAboutMissingSourceFolder(testCase)
            cd(testCase.makePartialCopy());
            testCase.verifyWarning(@() evalc("startup()"), ...
                "fuzzyPitch:startup:missingFolder");
        end

        function startupStopsWithoutConfiguration(testCase)
            copyRoot = testCase.makePartialCopy();
            delete(fullfile(copyRoot, "config", "projectConfig.m"));
            cd(copyRoot);
            testCase.verifyError(@() startup(), "fuzzyPitch:startup:missingConfig");
        end

        function mainIgnoresAnotherStartupFile(testCase)
            % A user may have a personal startup.m. It must not replace ours.
            otherFolder = testCase.makeEmptyFolder();
            writelines("error('The wrong startup.m was executed.')", ...
                fullfile(otherFolder, "startup.m"));
            addpath(testCase.ProjectRoot);
            cd(otherFolder);
            folderBefore = pwd;

            output = evalc("main()");

            testCase.verifySubstring(output, 'Project foundation: READY');
            testCase.verifyEqual(pwd, folderBefore);
        end

        function missingProductIsReportedAsNotInstalled(testCase)
            evalc("startup()");
            product = exampleProduct();
            product.folderName = "no_such_toolbox";

            environment = checkEnvironment(product);

            testCase.verifyFalse(environment.products.IsAvailable);
            testCase.verifyEqual(environment.products.Status, "Not installed");
        end

        function missingKeyFunctionMakesProductUnavailable(testCase)
            evalc("startup()");
            product = exampleProduct();
            product.keyFunction = "noSuchFunctionInMatlab";

            environment = checkEnvironment(product);

            testCase.verifyFalse(environment.products.IsAvailable);
            testCase.verifySubstring(environment.products.Status, "was not found");
        end

        function installedProductIsReportedAsAvailable(testCase)
            evalc("startup()");
            environment = checkEnvironment(exampleProduct());
            testCase.verifyTrue(environment.products.IsAvailable);
            testCase.verifyEqual(environment.products.Status, "Available");
        end

        function projectFunctionsDoNotShadowMathWorksFunctions(testCase)
            [~, info] = evalc("startup()");
            folders = [testCase.ProjectRoot, ...
                fullfile(testCase.ProjectRoot, info.config.sourceFolders)];

            conflicts = strings(1, 0);
            for folder = folders
                files = dir(fullfile(folder, "*.m"));
                for name = erase(string({files.name}), ".m")
                    matches = string(which(name, "-all"));
                    % A folder with a plus sign is a namespace. Its functions are
                    % called with the name of the namespace, so nothing is hidden.
                    matches = matches(~contains(matches, filesep + "+"));
                    if any(contains(matches, matlabroot) | startsWith(matches, "built-in"))
                        conflicts(end + 1) = name; %#ok<AGROW>
                    end
                end
            end
            testCase.verifyEmpty(conflicts);
        end
    end

    methods (Access = private)
        function folder = makeEmptyFolder(testCase)
            fixture = testCase.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture);
            folder = string(fixture.Folder);

            % Teardowns run in reverse order. These two therefore leave the
            % folder and take it off the path before the fixture deletes it.
            currentPath = path;
            testCase.addTeardown(@() path(currentPath));
            testCase.addTeardown(@() cd(testCase.ProjectRoot));
        end

        function copyRoot = makePartialCopy(testCase)
            % Copy only what startup needs, leaving out most source folders.
            copyRoot = testCase.makeEmptyFolder();
            copyfile(fullfile(testCase.ProjectRoot, "startup.m"), copyRoot);
            copyfile(fullfile(testCase.ProjectRoot, "config"), ...
                fullfile(copyRoot, "config"));
            copyfile(fullfile(testCase.ProjectRoot, "src", "utilities"), ...
                fullfile(copyRoot, "src", "utilities"));
        end
    end
end

function folders = currentPathFolders()
%CURRENTPATHFOLDERS Return the MATLAB path as a string array.
folders = split(string(path), pathsep);
end

function product = exampleProduct()
%EXAMPLEPRODUCT Describe MATLAB itself, which is always installed.
product.name = "Example product";
product.folderName = "matlab";
product.licenseFeature = "MATLAB";
product.keyFunction = "plot";
product.isRequired = true;
end
