classdef TurbineParametersTest < matlab.unittest.TestCase
    %TURBINEPARAMETERSTEST Check turbine values, units and error messages.

    properties
        Config
        Turbine
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(projectRoot, ["config", "src/turbine", "src/utilities"])));
            testCase.Config = turbineConfig();
            testCase.Turbine = getTurbineParameters();
        end
    end

    methods (Test)
        function sweptAreaMatchesTheReport(testCase)
            % The report states an actual swept area of 12,445.3 m^2 (p. 3).
            testCase.verifyEqual(testCase.Turbine.sweptArea, 12445.3, AbsTol=0.05);
        end

        function gearboxLinksRotorAndGeneratorSpeed(testCase)
            reference = testCase.Config.reference;
            testCase.verifyEqual(reference.ratedRotorSpeedRpm * reference.gearboxRatio, ...
                reference.ratedGeneratorSpeedRpm, AbsTol=0.05);
        end

        function ratedTorqueTimesSpeedIsRatedPower(testCase)
            % This fails if rotor-side and generator-side values, or rpm and
            % rad/s, are ever mixed.
            turbine = testCase.Turbine;
            mechanicalPower = turbine.generatorTorque * turbine.ratedRotorSpeed;
            testCase.verifyEqual(mechanicalPower, turbine.ratedMechanicalPower, RelTol=1e-5);
            testCase.verifyEqual(mechanicalPower * turbine.generatorEfficiency, ...
                turbine.ratedElectricalPower, RelTol=1e-4);
        end

        function ratedTipSpeedMatchesTheReport(testCase)
            % The report rounds the rated tip speed to 80 m/s (p. 2).
            tipSpeed = testCase.Turbine.ratedRotorSpeed * testCase.Turbine.rotorRadius;
            testCase.verifyEqual(tipSpeed, 80, AbsTol=0.5);
        end

        function reflectedGeneratorInertiaMatchesTheReport(testCase)
            % The report quotes 5,025,500 kg*m^2 on the low-speed shaft (p. 14).
            turbine = testCase.Turbine;
            testCase.verifyEqual(turbine.drivetrainInertia - turbine.rotorInertia, ...
                5025500, RelTol=1e-5);
        end

        function drivetrainInertiaMatchesThePublishedControllerGain(testCase)
            % The report calculates its proportional gain from the inertia with
            % equation 7-14 (p. 22). Solving it for the inertia gives a check
            % that is independent of the blade and hub values used here.
            proportionalGain = 0.01882681;    % s, Table 7-2, p. 27
            pitchSensitivity = 25.52e6;       % W/rad at 0 deg, Figure 7-3, p. 24
            dampingRatio = 0.7;               % p. 25
            naturalFrequency = 0.6;           % rad/s, p. 22
            turbine = testCase.Turbine;
            impliedInertia = proportionalGain * turbine.gearboxRatio * pitchSensitivity / ...
                (2 * turbine.ratedRotorSpeed * dampingRatio * naturalFrequency);
            testCase.verifyEqual(turbine.drivetrainInertia, impliedInertia, RelTol=1e-3);
        end

        function changedConfigurationChangesDerivedValues(testCase)
            config = testCase.Config;
            config.reference.airDensity = 1.0;
            config.reference.generatorInertia = 2 * config.reference.generatorInertia;
            changed = getTurbineParameters(config);
            testCase.verifyEqual(changed.airDensity, 1.0);
            testCase.verifyEqual(changed.drivetrainInertia - changed.rotorInertia, ...
                2 * (testCase.Turbine.drivetrainInertia - testCase.Turbine.rotorInertia), ...
                RelTol=1e-9);
        end

        function missingParameterIsNamed(testCase)
            config = testCase.Config;
            config.reference = rmfield(config.reference, "gearboxRatio");
            exception = testCase.captureError(config);
            testCase.verifyEqual(exception.identifier, ...
                'fuzzyPitch:getTurbineParameters:missingParameter');
            testCase.verifySubstring(exception.message, 'reference.gearboxRatio');
        end

        function unusableValuesAreRejected(testCase)
            for badValue = {-1, 0, NaN, Inf, [1 2], "63", 1i}
                config = testCase.Config;
                config.reference.rotorRadius = badValue{1};
                exception = testCase.captureError(config);
                testCase.verifyEqual(exception.identifier, ...
                    'fuzzyPitch:getTurbineParameters:invalidParameter');
            end
        end

        function inconsistentValuesAreRejected(testCase)
            tooEfficient = testCase.Config;
            tooEfficient.reference.generatorEfficiency = 1.1;
            wrongWindOrder = testCase.Config;
            wrongWindOrder.reference.ratedWindSpeed = 30;
            wrongPitchOrder = testCase.Config;
            wrongPitchOrder.reference.minPitchAngleDeg = 95;
            for config = {tooEfficient, wrongWindOrder, wrongPitchOrder}
                testCase.verifyError(@() getTurbineParameters(config{1}), ...
                    "fuzzyPitch:getTurbineParameters:invalidParameter");
            end
        end

        function tableHasTheDocumentedSizeAndPeak(testCase)
            table = readPowerCoefficientTable(testCase.Config.aerodynamics.tableFile);
            testCase.verifySize(table.powerCoefficient, [26 36]);
            testCase.verifyEqual(table.tipSpeedRatio([1 end]), [2; 14.5]);
            testCase.verifyEqual(table.pitchAngleDeg([1 end]), [-5 30]);
            % A known entry proves that rows and columns are not swapped.
            [peak, index] = max(table.powerCoefficient, [], "all");
            [row, column] = ind2sub(size(table.powerCoefficient), index);
            testCase.verifyEqual(peak, 0.465861);
            testCase.verifyEqual(table.tipSpeedRatio(row), 7.5);
            testCase.verifyEqual(table.pitchAngleDeg(column), 0);
        end

        function damagedTableFilesAreRejected(testCase)
            folder = testCase.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            original = readlines(fullfile(projectRoot, testCase.Config.aerodynamics.tableFile));

            shortFile = fullfile(folder, "short.txt");
            firstRow = find(startsWith(strip(original), "0.006673"), 1);
            writelines(original([1:firstRow - 1, firstRow + 1:end]), shortFile);
            testCase.verifyError(@() readPowerCoefficientTable(shortFile), ...
                "fuzzyPitch:readPowerCoefficientTable:sizeMismatch");

            noHeaderFile = fullfile(folder, "no_header.txt");
            writelines(original(~startsWith(original, "# TSR vector")), noHeaderFile);
            testCase.verifyError(@() readPowerCoefficientTable(noHeaderFile), ...
                "fuzzyPitch:readPowerCoefficientTable:missingSection");

            testCase.verifyError( ...
                @() readPowerCoefficientTable(fullfile(folder, "absent.txt")), ...
                "fuzzyPitch:readPowerCoefficientTable:fileNotFound");
        end
    end

    methods (Access = private)
        function exception = captureError(testCase, config)
            exception = MException.empty;
            try
                getTurbineParameters(config);
            catch exception
            end
            testCase.assertNotEmpty(exception, "The configuration was accepted.");
        end
    end
end
