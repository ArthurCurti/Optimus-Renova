
clc;
clear;

%% Input and output files
inputFile  = 'EOG_12.wnd';
outputFile = 'EOG_8MW_8ms.wnd';

%% IEC parameters
Vhub = 8;
D = 170;
Lambda1 = 42;
Iref = 0.16;
Vref = 42.5;

%% Calculate EOG gust amplitude
Ve1 = 0.8 * Vref;

sigma1 = Iref * (0.75*Vhub + 5.6);

Vgust = min( ...
    1.35*(Ve1 - Vhub), ...
    3.3*sigma1/(1 + 0.1*D/Lambda1));

%% Existing file gust peak
oldPeak = 4.198;

% IEC EOG peak factor
newPeak = 0.74 * Vgust;

scaleFactor = newPeak / oldPeak;

%% Read original file
lines = readlines(inputFile);

for i = 1:numel(lines)

    line = strtrim(lines(i));

    % Skip headers and empty lines
    if line == "" || startsWith(line,"!")
        continue;
    end

    values = split(line, sprintf('\t'));

    if numel(values) ~= 8
        continue;
    end

    data = str2double(values);

    if any(isnan(data))
        continue;
    end

    % Change mean wind speed: 12 -> 8 m/s
    data(2) = Vhub;

    % Scale the Gust Speed column
    data(8) = data(8) * scaleFactor;

    % Write modified row
    lines(i) = join(string(data), sprintf('\t'));

end

%% Save new file
writelines(lines, outputFile);

fprintf('New EOG file created: %s\n', outputFile);
fprintf('Vgust = %.3f m/s\n', Vgust);
fprintf('Maximum gust increment = %.3f m/s\n', newPeak);
fprintf('Scale factor = %.4f\n', scaleFactor);
