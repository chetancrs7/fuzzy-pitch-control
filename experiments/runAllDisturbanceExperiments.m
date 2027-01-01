function runAllDisturbanceExperiments()
%RUNALLDISTURBANCEEXPERIMENTS The seven experiments A to G and their checks.
%   Simulates every experiment of experimentConfig with both controllers, then
%   compares noise levels and filter times and examines the generated turbulence.
%   This takes several minutes. Every script also runs alone.
%
%   From the project folder:
%     run("experiments/runAllDisturbanceExperiments.m")

originalFolder = cd(fileparts(mfilename('fullpath')));
restoreFolder = onCleanup(@() cd(originalFolder));

for script = ["steady_state/runBaselineExperiment", ...            % A
        "turbulent_wind/runTurbulentWindExperiment", ...           % B
        "sensor_noise/runSensorNoiseExperiment", ...               % C
        "sensor_bias/runSensorBiasExperiments", ...                % D and E
        "sensor_noise/runFilterComparison", ...                    % F
        "combined_disturbances/runCombinedExperiment", ...         % G
        "turbulent_wind/runTurbulenceCheck", ...
        "sensor_noise/runNoiseLevelComparison"]
    run(script + ".m");
end
end
