classdef PidTuningTest < matlab.unittest.TestCase
    %PIDTUNINGTEST Check the tools that led to the PID gains.

    properties
        Turbine
        Actuator
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/controllers", "src/evaluation", "src/turbine", ...
                "src/utilities"])));
            testCase.Turbine = getTurbineParameters();
            testCase.Actuator = getPitchActuatorParameters();
        end
    end

    methods (Test)
        function linearModelPredictsSmallDeviations(testCase)
            turbine = testCase.Turbine;
            for windSpeed = [12 18 25]
                linear = linearizeTurbine(turbine, windSpeed);
                speedError = 0.002;          % rad/s
                pitchDeviation = deg2rad(0.05);
                aerodynamics = calculateAerodynamics(turbine, windSpeed, ...
                    turbine.ratedRotorSpeed + speedError, linear.pitchAngle + pitchDeviation);
                expected = calculateRotorAcceleration(turbine, aerodynamics.torque, ...
                    turbine.generatorTorque, turbine.ratedRotorSpeed + speedError);
                predicted = -linear.selfCorrection * speedError - linear.pitchEffect * pitchDeviation;
                testCase.verifyEqual(predicted, expected, RelTol=0.02);
            end
        end

        function linearModelAcceptsSeveralWindSpeeds(testCase)
            together = linearizeTurbine(testCase.Turbine, [14 20]);
            alone = linearizeTurbine(testCase.Turbine, 20);
            testCase.verifyEqual(together.pitchEffect(2), alone.pitchEffect, RelTol=1e-9);
            testCase.verifySize(together.selfCorrection, [1 2]);
        end

        function pitchActsMoreStronglyInHighWind(testCase)
            % The reason why one set of gains cannot suit every wind speed.
            linear = linearizeTurbine(testCase.Turbine, [12 25]);
            testCase.verifyEqual(linear.pitchEffect(2) / linear.pitchEffect(1), 5.87, AbsTol=0.05);
        end

        function calculatedGainsGiveTheRequestedMotion(testCase)
            % The roots of the closed loop without actuator lag must be the
            % chosen ones.
            linear = linearizeTurbine(testCase.Turbine, 16);
            gains = calculatePidGains(linear, 0.6, 0.7, 0.06);
            effect = linear.pitchEffect * deg2rad(1);
            actual = sort(roots([1, linear.selfCorrection + effect * gains.derivative, ...
                effect * gains.proportional, effect * gains.integral]));
            expected = sort([-0.06; roots([1, 2 * 0.7 * 0.6, 0.6^2])]);
            testCase.verifyEqual(actual, expected, AbsTol=1e-9);
        end

        function recoveryRateOfZeroGivesNoIntegral(testCase)
            gains = calculatePidGains(linearizeTurbine(testCase.Turbine, 16), 0.6, 0.7, 0);
            testCase.verifyEqual(gains.integral, 0);
        end

        function impossibleTargetIsReported(testCase)
            linear = linearizeTurbine(testCase.Turbine, 25);
            testCase.verifyError(@() calculatePidGains(linear, 0.1, 0.7, 0), ...
                "fuzzyPitch:calculatePidGains:targetTooSlow");
        end

        function dampingIsKnownForASimpleCase(testCase)
            % With a very fast actuator, no filter and short steps, the loop must
            % have the damping ratio for which its gains were calculated.
            linear = linearizeTurbine(testCase.Turbine, 16);
            config = pidConfig();
            config.derivativeFilterTime = 0;
            config.sampleTime = 1e-4;
            actuator = testCase.Actuator;
            actuator.timeConstant = 1e-4;
            for target = [0.3 0.7]
                config.gains = calculatePidGains(linear, 0.6, target, 0.06);
                testCase.verifyEqual(calculateLoopDamping(linear, config, actuator), target, AbsTol=0.001);
            end
        end

        function tunedGainsAreWellDampedAtEveryWindSpeed(testCase)
            % The criterion from docs/controller_design/pid_tuning.md.
            damping = calculateLoopDamping(linearizeTurbine(testCase.Turbine, 12:25), ...
                pidConfig(), testCase.Actuator);
            testCase.verifyGreaterThan(damping, 0.4);
        end

        function integralNeedsTheDerivative(testCase)
            config = pidConfig();
            config.gains = struct("proportional", 20, "integral", 1, "derivative", 0);
            damping = calculateLoopDamping(linearizeTurbine(testCase.Turbine, 12), ...
                config, testCase.Actuator);
            testCase.verifyLessThan(damping, 0);
        end
    end
end
