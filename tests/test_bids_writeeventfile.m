function test_bids_writeeventfile
    disp(which('bids_writeeventfile'));
    folder = tempname;
    mkdir(folder);
    cleanup = onCleanup(@() rmdir(folder, 's'));

    samplePath = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', samplePath);
    fileOut = fullfile(folder, 'sub-01_task-rest');
    tsv = '_events.tsv';

    bids_writeeventfile(EEG, fileOut);
    defaultText = fileread([fileOut tsv]);
    events = split(splitlines(strip(string(defaultText))), char(9));
    assert(size(events, 1) == numel(EEG.event) + 1, 'Expected one row per event');
    sample = events(1, :) == "sample";
    assert(sum(sample) == 1, 'Expected one sample column');
    assert(events(2, sample) == num2str(EEG.event(1).latency - 1), 'Unexpected first sample');

    fileOff = fullfile(folder, 'sub-01_task-off');
    bids_writeeventfile(EEG, fileOff, 'omitsample', 'off');
    assert(strcmp(defaultText, fileread([fileOff tsv])), 'Default output must match omitsample off');

    fileOn = fullfile(folder, 'sub-01_task-on');
    bids_writeeventfile(EEG, fileOn, 'omitsample', 'on');
    omitted = split(splitlines(strip(string(fileread([fileOn tsv])))), char(9));
    assert(isequal(omitted, events(:, ~sample)), 'omitsample on should remove only the sample column');
    disp('test_bids_writeeventfile: 3 cases passed');
end
