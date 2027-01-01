function comparison = runNoiseLevelComparison()
%RUNNOISELEVELCOMPARISON How much the size of the random errors matters.
%   Repeats experiment C with the same random numbers, multiplied by different
%   standard deviations. The smallest and the largest come from Table 3.1 of the
%   thesis named in disturbanceConfig: an encoder on the fast generator shaft, and
%   one on the slow rotor shaft. An error of the generator speed is divided by the
%   gear ratio when it is converted to the rotor.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

generatorEncoder = 0.0158 / turbineConfig().reference.gearboxRatio; % rad/s at the rotor
levels = [generatorEncoder 0.001 0.005 disturbanceConfig().sensor.noise.standardDeviation];

comparison = table();
for type = ["fuzzy", "pid"]
    for level = levels
        scenario = findScenario("sensor_noise");
        scenario.sensor.noise.standardDeviation = level;
        experiment = createExperiment(scenario, type, Duration=60);
        row = summarizeSimulation(experiment, simulateExperiment(experiment));
        row.NoiseLevel = level;
        comparison = [comparison; row]; %#ok<AGROW>
    end
end

fprintf("\nConstant wind of 18 m/s, 20 to 60 s\n");
fprintf("%-6s %26s %25s %10s %12s %8s\n", "", "Standard deviation", "Actual rotor speed", ...
    "Command", "Blades", "Limit");
for row = 1:height(comparison)
    entry = comparison(row, :);
    fprintf("%-6s %.5f rad/s, %.4f rpm %9.3f +/- %.3f rpm %5.2f °/s %6.1f °/min %6.1f %%\n", ...
        entry.Controller, entry.NoiseLevel, entry.NoiseLevel * 60 / (2 * pi), entry.MeanSpeed, ...
        entry.SpeedSpread, entry.CommandSpread, entry.BladeTravel, entry.LimitShare);
end
end
