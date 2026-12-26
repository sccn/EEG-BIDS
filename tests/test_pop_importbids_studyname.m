function test_pop_importbids_studyname
    folder = tempname;
    root = fullfile(folder, 'bids');
    eegDir = fullfile(root, 'sub-01', 'eeg');
    mkdir(eegDir);
    cleanup = onCleanup(@() rmdir(folder, 's'));

    samplePath = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', samplePath);
    pop_saveset(EEG, 'filename', 'sub-01_task-rest_eeg.set', 'filepath', eegDir);
    writeText(fullfile(root, 'dataset_description.json'), '{"Name":"Sample recording","BIDSVersion":"1.9.0"}');
    writeText(fullfile(eegDir, 'sub-01_task-rest_eeg.json'), '{"TaskName":"rest"}');

    out1 = fullfile(folder, 'explicit');
    out2 = fullfile(folder, 'default');
    [S, A] = pop_importbids(root, 'outputdir', out1, 'bidstask', 'rest', 'studyName', 'Mine');
    [T, B] = pop_importbids(root, 'outputdir', out2, 'bidstask', 'rest');
    assert(numel(A) == 1 && strcmp(S.task, 'task-rest'), 'Expected one rest dataset with studyName');
    assert(numel(B) == 1 && strcmp(T.task, 'task-rest'), 'Expected one rest dataset by default');

    savedS = load(fullfile(out1, 'Mine.study'), '-mat', 'STUDY');
    savedT = load(fullfile(out2, 'bids.study'), '-mat', 'STUDY');
    fprintf('Explicit name: returned "%s", saved "%s"\n', S.name, savedS.STUDY.name);
    fprintf('Default name: returned "%s", saved "%s"\n', T.name, savedT.STUDY.name);
    assert(strcmp(S.name, 'Mine') && strcmp(savedS.STUDY.name, 'Mine'), 'Expected the supplied study name');
    assert(strcmp(T.name, 'bids') && strcmp(savedT.STUDY.name, 'bids'), 'Expected the BIDS folder name');
end

function writeText(file, contents)
    fid = fopen(file, 'wt');
    fprintf(fid, '%s', contents);
    fclose(fid);
end
