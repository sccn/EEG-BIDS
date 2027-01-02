function test_pop_importbids_loosefile
% Only subject folders count as participants when participants.tsv is absent.
    sample = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', sample);
    EEG = eeg_checkset(EEG);
    folder = tempname;
    root = fullfile(folder, 'study');
    mkdir(root);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    fid = fopen(fullfile(root, 'dataset_description.json'), 'wt');
    fprintf(fid, '{"Name":"test","BIDSVersion":"1.9.0"}');
    fclose(fid);
    subjects = {'sub-01', 'sub-02'};
    for i = 1:2
        data = pop_select(EEG, 'channel', [3 4], 'point', [1 128] + (i-1)*128);
        samples{i} = data.data;
        eegDir = fullfile(root, subjects{i}, 'eeg');
        mkdir(eegDir);
        filename = [subjects{i} '_task-rest_eeg.set'];
        pop_saveset(data, 'filename', filename, 'filepath', eegDir, 'savemode', 'onefile');
    end
    assert(~isequal(samples{1}, samples{2}));
    loose = fullfile(root, 'sub-01_task-rest_eeg.set');
    copyfile(fullfile(root, 'sub-01', 'eeg', 'sub-01_task-rest_eeg.set'), loose);

    bids = checkImport(root, fullfile(folder, 'all'), subjects, samples);
    assert(isequal(bids.participants, {'participant_id'; 'sub-01'; 'sub-02'}));
    checkImport(root, fullfile(folder, 'index'), subjects(2), samples(2), 'subjects', 2);
    checkImport(root, fullfile(folder, 'label'), subjects(2), samples(2), 'subjects', {'02'});

    table = fullfile(root, 'participants.tsv');
    fid = fopen(table, 'wt');
    fprintf(fid, 'participant_id\nsub-01\nsub-02\n');
    fclose(fid);
    checkImport(root, fullfile(folder, 'listed'), subjects, samples);
    delete(table);
    delete(loose);
    checkImport(root, fullfile(folder, 'folders'), subjects, samples);
end

function bids = checkImport(root, out, subjects, samples, varargin)
    [S, A, bids] = pop_importbids(root, 'outputdir', out, varargin{:});
    assert(isempty(S.etc.bidsimportinfo.faileddatasets));
    assert(isequal({A.subject}, subjects));
    for i = 1:numel(A)
        disk = pop_loadset('filename', A(i).filename, 'filepath', A(i).filepath);
        assert(isequal(disk.data, samples{i}), 'Saved samples changed');
    end
end
