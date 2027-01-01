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
%       windType          - "constant", "step" or "ramp".
%       windSpeeds        - One wind speed, or the first and last one (m/s).
%       startTime         - Moment at which the wind starts to change (s).
%       rampDuration      - Length of the change (s), only for a ramp.
%       duration          - Simulated time (s).
%       initialSpeedRatio - Initial rotor speed divided by rated speed (-).
%
%   Every scenario stays above the rated wind speed of 11.4 m/s. The reasons
%   for the values are in docs/engineering/simulation_methodology.md.

% The controller and the actuator share one time step, so it is stored once.
config.timeStep = actuatorConfig().simulation.sampleTime; % s

% Every scenario, limit and model is the same for both controllers.
config.controllerType = "fuzzy";

% In constant wind, a rotor that starts at rated speed would stay there. The
% start at 105 % shows whether the controller brings it back.
constantWind = describeScenario("constant_wind", "Constant wind of 18 m/s, rotor starts 5 % too fast");
constantWind.windType = "constant";
constantWind.windSpeeds = 18;
constantWind.duration = 40;
constantWind.initialSpeedRatio = 1.05;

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

config.scenarios = [constantWind, windStep, windRamp, windDecrease];
end

function scenario = describeScenario(name, title)
%DESCRIBESCENARIO Scenario that starts at rated speed, to be completed.
scenario = struct("name", name, "title", title, "windType", "", "windSpeeds", [], ...
    "startTime", NaN, "rampDuration", NaN, "duration", NaN, "initialSpeedRatio", 1);
end
