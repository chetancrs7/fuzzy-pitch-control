function runReactionStrengthExperiment()
%RUNREACTIONSTRENGTHEXPERIMENT Compare the reaction with a known controller.
%   Part 1 compares the pitch rate for a constant speed error with the pitch
%   controller in the NREL report. Part 2 averages the command while the speed
%   swings evenly around the rated speed. No simulation is involved.

% Make the project functions available when the session is not initialised.
if isempty(which("createPitchFIS"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

config = fuzzyConfig();
fis = createPitchFIS(config);
compareWithReference(config, fis);
measureLean(config, fis);
end

function compareWithReference(config, fis)
%COMPAREWITHREFERENCE Pitch rate for an error that does not change.
%   For such an error, only the integral part of NREL's controller moves the
%   blades. Its gain falls with the pitch angle (NREL/TP-500-38060, Table 7-2,
%   p. 27).
integralGain = 0.008068634;                                 % at a pitch angle of 0
doublingAngle = deg2rad(6.302336);                          % rad, halves the gain
turbine = getTurbineParameters();
windSpeeds = [12 18 25];                                    % m/s
sharesOfRated = [-0.10 -0.05 -0.01 0.01 0.05 0.10];

pitchAngles = arrayfun(@(wind) findSteadyPitchAngle(turbine, wind), windSpeeds);
gains = integralGain ./ (1 + pitchAngles / doublingAngle);

fprintf("\nPitch rate for a constant speed error (deg/s)\n");
fprintf("  %-10s %8s", "Error", "Fuzzy");
fprintf("%16s", compose("NREL, %d m/s", windSpeeds));
fprintf("\n");
for share = sharesOfRated
    speedError = share * turbine.ratedRotorSpeed;           % rad/s
    [errorNorm, rateNorm] = normalizeFuzzyInputs(config, speedError, 0);
    fuzzyRate = scalePitchRateOutput(config, evalfis(fis, [errorNorm rateNorm]));
    % NREL's controller uses the speed of the generator, behind the gearbox.
    referenceRates = rad2deg(gains * turbine.gearboxRatio * speedError);
    fprintf("  %-10s %8.2f", compose("%+.0f %%", 100 * share), fuzzyRate);
    fprintf("%16.2f", referenceRates);
    fprintf("\n");
end
end

function measureLean(config, fis)
%MEASURELEAN Average command during an even swing of the rotor speed.
%   Both normalised inputs swing with the same size, a quarter period apart.
%   A symmetric rule base would give an average of zero. The balance point is
%   the constant offset of the speed error that makes the average zero.
angles = (0:359).' * pi / 180;
rpmPerUnit = config.scaling.maxSpeedError * 60 / (2 * pi);
swingRate = config.scaling.maxSpeedErrorRate / config.scaling.maxSpeedError;

fprintf("\nAverage command while the speed swings around the rated speed\n");
fprintf("  One swing takes %.0f s.\n", 2 * pi / swingRate);
fprintf("  %-14s %16s %26s\n", "Swing", "Average", "Balance point");
for amplitude = [0.05 0.1 0.2 0.3]
    average = @(offset) mean(evalfis(fis, ...
        [offset + amplitude * cos(angles), amplitude * sin(angles)]));
    balance = fzero(average, [-0.5 0.1]);
    fprintf("  %-14s %10.2f deg/s %17.3f rpm (%.2f %%)\n", ...
        compose("+-%.2f rpm", amplitude * rpmPerUnit), ...
        scalePitchRateOutput(config, average(0)), balance * rpmPerUnit, ...
        100 * balance * config.scaling.maxSpeedError / getTurbineParameters().ratedRotorSpeed);
end
end
