package org.jmtools;

import java.awt.Graphics2D;
import java.awt.Image;
import java.awt.Toolkit;
import java.awt.datatransfer.Clipboard;
import java.awt.datatransfer.DataFlavor;
import java.awt.image.BufferedImage;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.io.OutputStream;
import static java.nio.file.StandardOpenOption.CREATE_NEW;
import javax.imageio.ImageIO;
import javax.swing.ImageIcon;

public final class ClipboardImage {
    public static void main(String[] args) {
        try {
            if (args.length == 2 && "record".equals(args[0])) {
                Audio.record(Paths.get(args[1]).toAbsolutePath());
                return;
            }
            if (args.length == 2 && "play".equals(args[0])) {
                Audio.play(Paths.get(args[1]));
                return;
            }
            if (args.length != 1) throw new IllegalArgumentException("Expected a destination PNG path");
            Clipboard clipboard = Toolkit.getDefaultToolkit().getSystemClipboard();
            if (!clipboard.isDataFlavorAvailable(DataFlavor.imageFlavor)) return;
            Image image = (Image) clipboard.getData(DataFlavor.imageFlavor);
            ImageIcon loaded = new ImageIcon(image);
            BufferedImage png = new BufferedImage(loaded.getIconWidth(), loaded.getIconHeight(),
                    BufferedImage.TYPE_INT_ARGB);
            Graphics2D graphics = png.createGraphics();
            try {
                graphics.drawImage(image, 0, 0, null);
            } finally {
                graphics.dispose();
            }
            Path path = Paths.get(args[0]);
            OutputStream stream = Files.newOutputStream(path, CREATE_NEW);
            try (OutputStream out = stream) {
                if (!ImageIO.write(png, "png", out)) throw new IllegalStateException("PNG writer unavailable");
            } catch (Exception failure) {
                Files.deleteIfExists(path);
                throw failure;
            }
        } catch (Exception failure) {
            System.err.println(failure.toString());
            System.exit(1);
        }
    }
}
