function config = experimentConfig()
%EXPERIMENTCONFIG The seven experiments with turbulence and sensor errors.
%   CONFIG = EXPERIMENTCONFIG() returns the field scenarios, a structure array in
%   the format of simulationConfig().scenarios. Each element works with either
%   controller:
%
%     results = simulateExperiment(createExperiment("sensor_noise", "pid"));
%
%   Experiment  Name                    What differs from the baseline
%   A           baseline                nothing, the rotor starts 5 % too fast
%   B           turbulent_wind          wind
%   C           sensor_noise            random measurement errors
%   D           positive_bias           sensor reports too much for a minute
%   E           negative_bias           sensor reports too little for a minute
%   F           sensor_filter           as C, with a filter
%   G           combined_disturbances   as B and C together, with the bias of D
%
%   Seeds: experiments B and G contain the same wind, and C, F and G the same
%   random errors. A difference between them is therefore caused by the setting
%   that differs, and not by chance.
%
%   The reasons for the values are in docs/engineering/experiment_framework.md.

% Every experiment uses the same mean wind speed in the middle of the above-rated
% range. In the baseline, something must happen first: a rotor that starts at
% rated speed in constant wind would stay there.
baseline = findBaseline();
baseline.name = "baseline";
baseline.title = "Constant wind, exact measurement";
baseline.duration = 120;                                % s
baseline.initialSpeedRatio = 1.05;

undisturbed = baseline;
undisturbed.initialSpeedRatio = 1;

% Turbulence intensity is defined for ten minutes. With 10 %, the wind stays above
% the rated speed of 11.4 m/s, where the turbine model is valid.
turbulentWind = undisturbed;
turbulentWind.name = "turbulent_wind";
turbulentWind.title = "Turbulent wind, exact measurement";
turbulentWind.turbulence.isEnabled = true;
turbulentWind.turbulence.intensity = 0.10;
turbulentWind.turbulence.seed = 1;
turbulentWind.duration = 600;                           % s

sensorNoise = undisturbed;
sensorNoise.name = "sensor_noise";
sensorNoise.title = "Constant wind, noisy measurement";
sensorNoise.sensor.noise.isEnabled = true;
sensorNoise.sensor.noise.seed = 1;

% The bias is 1 % of rated speed. It comes and goes, so that both the transition
% and the steady state can be seen.
positiveBias = undisturbed;
positiveBias.name = "positive_bias";
positiveBias.title = "Constant wind, measurement 1 % too high from 20 to 80 s";
positiveBias.sensor.bias.value = 0.01 * turbineConfig().reference.ratedRotorSpeedRpm * 2 * pi / 60;
positiveBias.sensor.bias.startTime = 20;                % s
positiveBias.sensor.bias.endTime = 80;                  % s

negativeBias = positiveBias;
negativeBias.name = "negative_bias";
negativeBias.title = "Constant wind, measurement 1 % too low from 20 to 80 s";
negativeBias.sensor.bias.value = -positiveBias.sensor.bias.value;

% The filter time is NREL's, and was not chosen by its effect on the results.
sensorFilter = sensorNoise;
sensorFilter.name = "sensor_filter";
sensorFilter.title = "Constant wind, noisy measurement with filter";
sensorFilter.sensor.filter.isEnabled = true;

combined = turbulentWind;
combined.name = "combined_disturbances";
combined.title = "Turbulent wind, noisy measurement that is 1 % too high";
combined.sensor.noise = sensorNoise.sensor.noise;
combined.sensor.bias.value = positiveBias.sensor.bias.value;

config.scenarios = [baseline, turbulentWind, sensorNoise, positiveBias, negativeBias, ...
    sensorFilter, combined];
end

function scenario = findBaseline()
%FINDBASELINE The existing scenario with constant wind, without any disturbance.
scenarios = simulationConfig().scenarios;
scenario = scenarios([scenarios.name] == "steady_state");
end
