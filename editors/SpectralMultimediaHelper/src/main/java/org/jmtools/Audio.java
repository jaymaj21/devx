package org.jmtools;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.concurrent.FutureTask;
import javax.sound.sampled.*;
import javax.swing.JOptionPane;

final class Audio {
    static void record(Path destination) throws Exception {
        AudioFormat format = new AudioFormat(44100, 16, 1, true, false);
        Path temp = Files.createTempFile(destination.getParent(), "recording-", ".wav");
        try (TargetDataLine microphone = AudioSystem.getTargetDataLine(format)) {
            microphone.open(format);
            microphone.start();
            FutureTask<Integer> writer = new FutureTask<>(() -> {
                try (AudioInputStream input = new AudioInputStream(microphone)) {
                    return AudioSystem.write(input, AudioFileFormat.Type.WAVE, temp.toFile());
                }
            });
            new Thread(writer, "wav-writer").start();
            int choice;
            try {
                choice = JOptionPane.showOptionDialog(null, "Recording from the default microphone.",
                        "Spectral recording", JOptionPane.DEFAULT_OPTION, JOptionPane.PLAIN_MESSAGE,
                        null, new String[]{"Stop and insert", "Cancel"}, "Stop and insert");
            } finally {
                microphone.stop();
                microphone.close();
            }
            writer.get();
            if (choice == 0) {
                try (AudioInputStream saved = AudioSystem.getAudioInputStream(temp.toFile())) {
                    if (saved.getFrameLength() <= 0) throw new IllegalStateException("No audio captured");
                }
                saveVoiceRecording(temp, destination);
            }
        } finally {
            Files.deleteIfExists(temp);
        }
    }

    static void saveVoiceRecording(Path source, Path destination) throws Exception {
        AudioFormat pcm = new AudioFormat(16000, 16, 1, true, false);
        Path encoded = Files.createTempFile(destination.getParent(), "voice-", ".wav");
        try {
            try (AudioInputStream original = AudioSystem.getAudioInputStream(source.toFile());
                 AudioInputStream speech = AudioSystem.getAudioInputStream(pcm, original);
                 AudioInputStream compact = AudioSystem.getAudioInputStream(AudioFormat.Encoding.ULAW, speech)) {
                AudioSystem.write(compact, AudioFileFormat.Type.WAVE, encoded.toFile());
            }
            Files.move(encoded, destination);
        } finally {
            Files.deleteIfExists(encoded);
        }
    }

    static void play(Path file) throws Exception {
        try (AudioInputStream original = AudioSystem.getAudioInputStream(file.toFile());
             AudioInputStream input = AudioSystem.getAudioInputStream(AudioFormat.Encoding.PCM_SIGNED, original);
             SourceDataLine output = AudioSystem.getSourceDataLine(input.getFormat())) {
            output.open(input.getFormat());
            output.start();
            byte[] buffer = new byte[4096 * input.getFormat().getFrameSize()];
            int count;
            while ((count = input.read(buffer)) != -1) {
                output.write(buffer, 0, count);
            }
            output.drain();
        }
    }
}
