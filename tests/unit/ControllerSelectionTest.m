classdef ControllerSelectionTest < matlab.unittest.TestCase
    %CONTROLLERSELECTIONTEST Check that both controllers are interchangeable.

    methods (TestClassSetup)
        function addSourceFolders(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/controllers", "src/fis"])));
        end
    end

    methods (Test)
        function typeSelectsThePidController(testCase)
            for type = ["pid", "PID", "Pid"]
                testCase.verifyEqual(createController(type).name, "pid");
            end
        end

        function typeSelectsTheFuzzyController(testCase)
            testCase.assumeNotEmpty(which("mamfis"), "Fuzzy Logic Toolbox is not installed.");
            testCase.verifyEqual(createController("FUZZY").name, "fuzzy");
        end

        function configurationSelectsTheDefault(testCase)
            testCase.assumeNotEmpty(which("mamfis"), "Fuzzy Logic Toolbox is not installed.");
            testCase.verifyEqual(createController().name, lower(simulationConfig().controllerType));
        end

        function bothControllersHaveTheSameInterface(testCase)
            testCase.assumeNotEmpty(which("mamfis"), "Fuzzy Logic Toolbox is not installed.");
            fuzzy = createController("fuzzy");
            pid = createController("pid");
            testCase.verifyEqual(sort(fieldnames(pid)), sort(fieldnames(fuzzy)));

            % These fields make the recorded results comparable.
            shared = ["time", "speedError", "speedErrorRate", "pitchRateCommandDeg"];
            for controller = {fuzzy, pid}
                testCase.verifyTrue(all(isfield(controller{1}.initialState, shared)));
                [state, command] = controller{1}.update(controller{1}.initialState, 1.28, 1.267, 0);
                testCase.verifyEqual(state.pitchRateCommandDeg, command);
                testCase.verifyGreaterThan(command, 0);
            end
        end

        function unknownTypeIsRejected(testCase)
            testCase.verifyError(@() createController("neural"), ...
                "fuzzyPitch:createController:unknownType");
        end
    end
end
