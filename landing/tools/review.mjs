// Build an offline comparison page next to the exported MP4s. This tool and
// the finished movies are intentionally outside the production bundle.
import { execFileSync } from 'node:child_process'
import { cp, readFile, readdir, writeFile } from 'node:fs/promises'
import path from 'node:path'
import { cuts, duration } from '../src/story/model.ts'
import { copy } from '../src/story/language.ts'

const folder = path.resolve(process.argv[2] ?? '../build/ruella-intro')
const movies = {}
for (const file of await readdir(folder)) {
  const match = /^Ask-Ruella-(en|tr)-(tall|wide)\.mp4$/.exec(file)
  if (!match) continue
  const [, lang, shape] = match
  const metadata = JSON.parse(
    execFileSync(
      'ffprobe',
      [
        '-v',
        'error',
        '-of',
        'json',
        '-show_entries',
        'stream=codec_name,width,height,nb_frames,avg_frame_rate,duration',
        path.join(folder, file),
      ],
      { encoding: 'utf8' },
    ),
  )
  const [track] = metadata.streams
  const [n, d] = track.avg_frame_rate.split('/').map(Number)
  const fps = n / d
  const [width, height] = shape === 'wide' ? [1600, 900] : [900, 1600]
  if (
    metadata.streams.length !== 1 ||
    track.codec_name !== 'h264' ||
    track.width !== width ||
    track.height !== height ||
    !Number.isInteger(fps) ||
    Number(track.nb_frames) !== Math.round(duration * fps) ||
    Math.abs(Number(track.duration) - duration) > 1 / fps
  )
    throw Error('Check the export of ' + file)
  movies[lang] ??= {}
  movies[lang][shape] = { file, fps }
  console.log(file, track.width + '×' + track.height, fps + ' fps', track.nb_frames + ' frames')
}
if (!Object.keys(movies).length) throw Error('Export a review movie with npm run render first.')

const data = {
  duration,
  movies,
  scenes: cuts.map(({ id, start }) => ({ start, en: copy.en.captions[id], tr: copy.tr.captions[id] })),
}
const template = await readFile(new URL('./review.html', import.meta.url), 'utf8')
const page = template.replace('__FILM_DATA__', () => JSON.stringify(data).replaceAll('<', '\\u003c'))
const dest = path.join(folder, 'review.html')
await cp(new URL('../public/_l/fonts/', import.meta.url), path.join(folder, 'review-fonts'), {
  recursive: true,
})
await writeFile(dest, page)
console.log(dest)
