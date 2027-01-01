function config = simulationConfig()
%SIMULATIONCONFIG Settings of the closed-loop simulation.
%   CONFIG = SIMULATIONCONFIG() returns the time step, the selected controller
%   and the wind scenarios. The design values of the controllers are in
%   fuzzyConfig and pidConfig.
%
%   Fields:
%     timeStep       - Time between two controller updates (s).
%     controllerType - Controller that createController builds by default:
%                      "fuzzy" or "pid".
%     scenarios      - Structure array with one element per wind scenario:
%       name              - Short name, used to select it and in file names.
%       title             - Description for figures.
%       windType          - "constant", "step", "ramp" or "sequence".
%       windSpeeds        - The first wind speed and the one after each change
%                           (m/s). The first one is the initial wind speed.
%       startTime         - Moment at which each change starts (s).
%       rampDuration      - Length of each change (s), not used by a step.
%       duration          - Simulated time (s).
%       initialSpeedRatio - Initial rotor speed divided by rated speed (-).
%       turbulence        - Structure from disturbanceConfig, switched off.
%       sensor            - Structure from disturbanceConfig, switched off.
%   NaN marks a value that the type of wind does not use. experimentConfig
%   contains the experiments with turbulence and sensor errors.
%
%   Every scenario stays above the rated wind speed of 11.4 m/s. The reasons
%   for the values are in docs/engineering/simulation_scenarios.md.

% The controller and the actuator share one time step, so it is stored once.
config.timeStep = actuatorConfig().simulation.sampleTime; % s

% Every scenario, limit and model is the same for both controllers.
config.controllerType = "fuzzy";

% In constant wind, a rotor that starts at rated speed would stay there. The
% start at 105 % shows whether the controller brings it back and then holds it.
steadyState = describeScenario("steady_state", "Constant wind of 18 m/s, rotor starts 5 % too fast");
steadyState.windType = "constant";
steadyState.windSpeeds = 18;
steadyState.duration = 40;
steadyState.initialSpeedRatio = 1.05;

windStep = describeScenario("wind_step", "Sudden wind increase from 14 to 16 m/s");
windStep.windType = "step";
windStep.windSpeeds = [14 16];
windStep.startTime = 10;
windStep.duration = 50;

windRamp = describeScenario("wind_ramp", "Gradual wind increase from 13 to 20 m/s");
windRamp.windType = "ramp";
windRamp.windSpeeds = [13 20];
windRamp.startTime = 10;
windRamp.rampDuration = 40;
windRamp.duration = 80;

% The mirror image of the increase, so that both directions can be compared.
windDecrease = windRamp;
windDecrease.name = "wind_decrease";
windDecrease.title = "Gradual wind decrease from 20 to 13 m/s";
windDecrease.windSpeeds = flip(windRamp.windSpeeds);

% Two increases and two decreases. Each direction occurs once suddenly and once
% gradually, and the rotor has 15 to 25 s to settle before the next change.
multipleChanges = describeScenario("multiple_wind_changes", ...
    "Repeated wind changes between 14 and 18 m/s");
multipleChanges.windType = "sequence";
multipleChanges.windSpeeds = [15 17 14 18 16];
multipleChanges.startTime = [10 35 60 95];
multipleChanges.rampDuration = [0 10 20 0];
multipleChanges.duration = 130;

config.scenarios = [steadyState, windStep, windRamp, windDecrease, multipleChanges];
end

function scenario = describeScenario(name, title)
%DESCRIBESCENARIO Undisturbed scenario that starts at rated speed, to be completed.
scenario = struct("name", name, "title", title, "windType", "", "windSpeeds", [], ...
    "startTime", NaN, "rampDuration", NaN, "duration", NaN, "initialSpeedRatio", 1, ...
    "turbulence", disturbanceConfig().turbulence, "sensor", disturbanceConfig().sensor);
end
