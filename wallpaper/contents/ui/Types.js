.pragma library

// density is 0..100; accent is the type's own default colour.
var list = [
    { id: "aurora",        name: "Aurora ribbons", desc: "Curtains of polar light sway over a dark ridge and a field of stars.", accent: "#3ddc97", density: 55, label: "Curtains" },
    { id: "rain",          name: "Rain on glass",  desc: "Droplets bead and run down a window over blurred city lights.",        accent: "#ffb35c", density: 50, label: "Rain" },
    { id: "matrix",        name: "Code rain",      desc: "Columns of glyphs fall and flicker, with bright leading characters.",   accent: "#3dff7a", density: 55, label: "Streams" },
    { id: "lava",          name: "Lava lamp",      desc: "Soft wax blobs rise, merge and split in a warm glow.",                  accent: "#ff5a36", density: 45, label: "Blobs" },
    { id: "constellation", name: "Constellation",  desc: "Drifting points link into a web that gathers around a roaming light.",  accent: "#7cc4ff", density: 50, label: "Points" },
    { id: "synthwave",     name: "Synthwave grid", desc: "A neon grid scrolls toward a striped sun behind wireframe mountains.",  accent: "#ff3cac", density: 50, label: "Grid lines" },
    { id: "sakura",        name: "Sakura drift",   desc: "Cherry blossom petals tumble on a gusting breeze below a flowering branch.", accent: "#ffb7c5", density: 45, label: "Petals" },
    { id: "diwali",        name: "Diwali night",   desc: "Fireworks burst over a temple skyline while sky lanterns rise above a row of flickering diyas.", accent: "#ffa629", density: 50, label: "Lanterns" },
    { id: "topo",          name: "Topographic",    desc: "Contour lines of a slowly shifting terrain with a roaming hill.",       accent: "#e8c37a", density: 50, label: "Contours" },
    { id: "singularity",   name: "Singularity",    desc: "A looping orange black hole: video, so only speed and the pause option apply.", accent: "#ff7a1a", density: 50, label: "Density", video: true, src: "../media/singularity.mp4", poster: "../media/singularity.jpg" },
    { id: "picture",       name: "Picture",        desc: "Your own picture. Its subject is cut out so desktop widgets can sit behind it. Add the Dockyard Subject widget to the desktop to show the cutout.", accent: "#7cc4ff", density: 50, label: "Density", picture: true },
    { id: "liquid",        name: "Liquid flow",    desc: "Slow flowing liquid colour. Pick a preset or set the base and three flow colours.", accent: "#0A84FF", density: 50, label: "Density", liquid: true }
];

function find(id) {
    for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
    return list[0];
}
