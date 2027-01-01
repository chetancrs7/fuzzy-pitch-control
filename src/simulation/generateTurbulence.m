function [time, turbulence] = generateTurbulence(settings, meanWindSpeed, rotorRadius, duration)
%GENERATETURBULENCE Random wind fluctuations with a realistic rhythm.
%   [TIME, TURBULENCE] = GENERATETURBULENCE(SETTINGS, MEANWINDSPEED,
%   ROTORRADIUS, DURATION) returns the difference between the wind speed and its
%   mean (m/s), from 0 to at least DURATION. Both outputs are columns.
%
%   Inputs:
%     settings      - Structure in the format of disturbanceConfig().turbulence.
%     meanWindSpeed - (m/s)
%     rotorRadius   - (m) Used for the average over the rotor.
%     duration      - (s)
%
%   Method: the signal is a sum of cosine waves. Every wave has a frequency f, a
%   size that follows from the Kaimal spectrum of IEC 61400-1, and a random
%   starting phase. This is the spectral method of NREL's TurbSim:
%
%     S(f) = 4 * sigma^2 * (L / V) / (1 + 6 * f * L / V)^(5/3)
%
%   S says how much of the fluctuation belongs to each frequency. sigma is the
%   intensity times the mean wind speed V, and L the length scale. Slow waves are
%   large and fast waves are small, so neighbouring values are related.
%
%   The phases are the only random part. Every seed therefore gives
%     - exactly the requested mean, and
%     - at one point, exactly the requested standard deviation.
%   Averaged over the rotor, the standard deviation is smaller, because small
%   eddies cancel out. The signal repeats after its end, and another duration
%   gives another signal.
%
%   This is one wind speed along the wind direction. It is not a complete
%   turbulence model in the sense of IEC 61400-1. See
%   docs/engineering/wind_disturbance_modelling.md for sources and limits.

arguments
    settings (1,1) struct
    meanWindSpeed (1,1) double {mustBeReal, mustBeFinite, mustBePositive}
    rotorRadius (1,1) double {mustBeReal, mustBeFinite, mustBePositive}
    duration (1,1) double {mustBeReal, mustBeFinite, mustBePositive}
end

% The tolerance keeps a rounding error from adding a step.
stepCount = ceil(duration / settings.sampleTime - 1e-6);
if stepCount < 4
    error("fuzzyPitch:generateTurbulence:tooShort", ...
        "Turbulence needs at least four steps, but %g s contain only %d steps of %g s.", ...
        duration, stepCount, settings.sampleTime);
end

% Waves that fit into the duration a whole number of times, up to just below the
% highest frequency that the sample time can represent.
waveNumbers = (1:ceil(stepCount / 2) - 1).';
frequencyStep = 1 / (stepCount * settings.sampleTime);
frequencies = waveNumbers * frequencyStep;

timeScale = settings.lengthScale / meanWindSpeed;
spectrum = 4 * timeScale ./ (1 + 6 * frequencies * timeScale) .^ (5/3);

% A finite signal contains neither endlessly slow nor endlessly fast waves. The
% remaining ones are scaled up so that they add up to the requested intensity.
variances = spectrum / sum(spectrum) * (settings.intensity * meanWindSpeed)^2;
if settings.isRotorAveraged
    variances = variances .* calculateRotorAveraging( ...
        frequencies, meanWindSpeed, rotorRadius, settings);
end

% A wave with the amplitude a has the variance a^2 / 2. The inverse Fourier
% transform adds all waves at once.
phases = 2 * pi * rand(createRandomStream("turbulence", settings.seed), numel(waveNumbers), 1);
coefficients = zeros(stepCount, 1);
coefficients(waveNumbers + 1) = stepCount / 2 * sqrt(2 * variances) .* exp(1i * phases);
coefficients(stepCount - waveNumbers + 1) = conj(coefficients(waveNumbers + 1));
turbulence = real(ifft(coefficients));

time = (0:stepCount).' * settings.sampleTime;
turbulence(end + 1) = turbulence(1);
end
