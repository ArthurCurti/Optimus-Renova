
clc;
clear;
close all;

%% 1. Select folder
folderPath = uigetdir(pwd, 'Select OpenFAST Results Folder');

if folderPath == 0
    return;
end

files = dir(fullfile(folderPath, '*.out'));

if isempty(files)
    error('No .out files found in selected folder.');
end

%% 2. Settings
velocityStep = 0.5;  % Wind velocity bin width (m/s)

% Optional: Ignore initial transient time
ignoreInitialTime = 100; % seconds

AllVelocity = [];
AllPower = [];

%% 3. Read OpenFAST files
for k = 1:length(files)

    filePath = fullfile(folderPath, files(k).name);

    fprintf('Reading file: %s\n', files(k).name);

    % Read header and channel names
    fid = fopen(filePath, 'r');

    if fid == -1
        warning('Cannot open %s', files(k).name);
        continue;
    end

    % Read first 6 header lines
    for j = 1:6
        fgetl(fid);
    end

    channelLine = strsplit(strtrim(fgetl(fid)));
    unitLine = strsplit(strtrim(fgetl(fid)));

    fclose(fid);

    % Find required channels
    velocityIndex = find(strcmp(channelLine, 'Wind1VelX'), 1);
    powerIndex = find(strcmp(channelLine, 'GenPwr'), 1);

    if isempty(velocityIndex) || isempty(powerIndex)
        warning('Channels not found in %s', files(k).name);
        continue;
    end

    % Read numerical data after header
    data = readmatrix(filePath, ...
        'FileType','text', ...
        'NumHeaderLines',8);

    % Extract data
    time = data(:,1);
    velocity = data(:,velocityIndex);
    power = data(:,powerIndex);

    % Remove transient period
    valid = time >= ignoreInitialTime & ...
            isfinite(velocity) & isfinite(power);

    velocity = velocity(valid);
    power = power(valid);

    % Store results
    AllVelocity = [AllVelocity; velocity];
    AllPower = [AllPower; power];

end

%% 4. Check results
if isempty(AllVelocity)
    error('No valid Wind1VelX and GenPwr data found.');
end

%% 5. Calculate average power
velocityBins = round(AllVelocity / velocityStep) * velocityStep;

uniqueVelocity = unique(velocityBins);

averagePower = zeros(size(uniqueVelocity));

for k = 1:length(uniqueVelocity)

    idx = velocityBins == uniqueVelocity(k);

    averagePower(k) = mean(AllPower(idx));

end

%% 6. Plot Power Curve
figure('Color','w');

plot(uniqueVelocity, averagePower, ...
    '-o', 'LineWidth', 2, 'MarkerSize', 5);

grid on;
xlabel('Wind Velocity (m/s)');
ylabel('Average Generator Power (kW)');

title('OPTIMUS 8 MW - Average Power Curve');

set(gca,'FontSize',12);

%% 7. Export Excel
Results = table(uniqueVelocity, averagePower, ...
    'VariableNames', ...
    {'Wind1VelX_ms','Average_GenPwr_kW'});

writetable(Results, ...
    fullfile(folderPath,'Average_Power_Curve.xlsx'));

fprintf('\nPower Curve generated successfully!\n');
