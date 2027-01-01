function statistics = runTurbulenceCheck()
%RUNTURBULENCECHECK Compare the generated turbulence with its specification.
%   Generates the wind of experiment B with different seeds, at one point and
%   averaged over the rotor, and measures the mean, the spread and how long
%   neighbouring values stay similar. A figure compares the frequencies in the
%   signal with the Kaimal spectrum. No turbine is simulated.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

scenario = findScenario("turbulent_wind");
settings = scenario.turbulence;
meanWindSpeed = scenario.windSpeeds;
radius = getTurbineParameters().rotorRadius;
generate = @(settings) generateTurbulence(settings, meanWindSpeed, radius, scenario.duration);

fprintf("\nMean %.0f m/s, turbulence intensity %.0f %%, %.0f s, every %.2f s\n", ...
    meanWindSpeed, 100 * settings.intensity, scenario.duration, settings.sampleTime);
fprintf("%-15s %5s %10s %10s %16s %12s %20s\n", "", "Seed", "Mean", "Spread", ...
    "Lowest, highest", "Similar for", "Largest change in 1 s");
statistics = table();
for isRotorAveraged = [false true]
    settings.isRotorAveraged = isRotorAveraged;
    for seed = 1:5
        settings.seed = seed;
        [~, turbulence] = generate(settings);
        statistics = [statistics; measureSignal(settings, meanWindSpeed + turbulence(1:end-1))]; %#ok<AGROW>
        row = statistics(end, :);
        fprintf("%-15s %5d %6.2f m/s %6.3f m/s %6.2f %5.2f m/s %9.1f s %16.2f m/s\n", ...
            row.Place, row.Seed, row.Mean, row.Spread, row.Lowest, row.Highest, ...
            row.SimilarFor, row.LargestChange);
    end
end

figureHandle = plotTurbulence(scenario.turbulence, meanWindSpeed, generate);
figurePath = saveExperimentOutput("turbulence_spectrum", figureHandle, struct("statistics", statistics));
close(figureHandle);
fprintf("  Figure: %s\n", figurePath);
end

function row = measureSignal(settings, windSpeed)
%MEASURESIGNAL Numbers that describe one generated wind speed.
deviation = windSpeed - mean(windSpeed);
% Similarity with the same signal some time later, 1 for identical. The time at
% which it has fallen to 1/e is a common measure of the memory of a signal.
similarity = real(ifft(abs(fft(deviation)) .^ 2)) / sum(deviation .^ 2);
similarFor = (find(similarity < exp(-1), 1) - 1) * settings.sampleTime;
stepsPerSecond = round(1 / settings.sampleTime);
largestChange = max(abs(windSpeed(1 + stepsPerSecond:end) - windSpeed(1:end - stepsPerSecond)));
place = "At one point";
if settings.isRotorAveraged
    place = "Rotor average";
end
row = table(place, settings.seed, mean(windSpeed), std(windSpeed, 1), min(windSpeed), ...
    max(windSpeed), similarFor, largestChange, 'VariableNames', ["Place", "Seed", "Mean", ...
    "Spread", "Lowest", "Highest", "SimilarFor", "LargestChange"]);
end

function figureHandle = plotTurbulence(settings, meanWindSpeed, generate)
%PLOTTURBULENCE The signal over time and the frequencies that it contains.
figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 50 1000 420]);
layout = tiledlayout(figureHandle, 1, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, sprintf("Generated turbulence at %.0f m/s with %.0f %% intensity", ...
    meanWindSpeed, 100 * settings.intensity), "FontSize", 12, "FontWeight", "bold");
timeAxes = nexttile(layout);
spectrumAxes = nexttile(layout);
applyPlotStyle(timeAxes);
applyPlotStyle(spectrumAxes);

for isRotorAveraged = [false true]
    settings.isRotorAveraged = isRotorAveraged;
    [time, turbulence] = generate(settings);
    isShown = time <= 120;
    plot(timeAxes, time(isShown), meanWindSpeed + turbulence(isShown), "LineWidth", 1 + 0.75 * isRotorAveraged);

    % One-sided power spectral density of the signal.
    count = numel(turbulence) - 1;
    duration = time(end);
    transform = fft(turbulence(1:count)) / count;
    waveNumbers = (1:ceil(count / 2) - 1).';
    frequencies = waveNumbers / duration;
    density = 2 * abs(transform(waveNumbers + 1)) .^ 2 * duration;
    plot(spectrumAxes, frequencies, density, "LineWidth", 1.75);
end
timeScale = settings.lengthScale / meanWindSpeed;
kaimal = 4 * (settings.intensity * meanWindSpeed)^2 * timeScale ./ ...
    (1 + 6 * frequencies * timeScale) .^ (5/3);
plot(spectrumAxes, frequencies, kaimal, "--", "Color", [0.25 0.25 0.25], "LineWidth", 1.25);

title(timeAxes, "First two minutes", "FontSize", 10, "FontWeight", "normal");
xlabel(timeAxes, "Time (s)");
ylabel(timeAxes, "Wind speed (m/s)");
legend(timeAxes, ["At one point", "Averaged over the rotor"], "Location", "best", "Box", "off");
set(spectrumAxes, "XScale", "log", "YScale", "log");
ylim(spectrumAxes, [1e-7 1e3]);
title(spectrumAxes, "Share of each frequency", "FontSize", 10, "FontWeight", "normal");
xlabel(spectrumAxes, "Frequency (Hz)");
ylabel(spectrumAxes, "Power spectral density (m²/s)");
legend(spectrumAxes, ["At one point", "Averaged over the rotor", "Kaimal spectrum"], ...
    "Location", "southwest", "Box", "off");
end
