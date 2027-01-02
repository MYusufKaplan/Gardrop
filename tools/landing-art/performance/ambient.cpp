// Independent three-second performances, in local pixels relative to ambient.sh.
// Keep the poster in registration through the initial and final holds.
#include "studio.h"

namespace studio {
struct Gesture {
    Image still = readImage(), room = still;

    // Complete a few pixels of wall, counter or floor behind a moving silhouette.
    // Extend the nearest visible texture, then soften the newly exposed paint.
    void extend(const Matte &m) {
        vector<int> boundary, fill;
        vector<bool> clear(W*H,true);
        for (int y=m.top;y<=m.bottom;++y) for(int x=m.left;x<=m.right;++x) {
            if (m.a[at(x,y)]<.15f) continue;
            for (int j=max(y-2,0);j<=min(y+2,H-1);++j)
                for(int k=max(x-2,0);k<=min(x+2,W-1);++k) clear[at(k,j)]=false;
        }
        for(int i=W+1;i<W*(H-1)-1;++i) {
            if (!clear[i]) fill.push_back(i);
            else if (!clear[i-1] || !clear[i+1] || !clear[i-W] || !clear[i+W]) boundary.push_back(i);
        }
        for (size_t j=0;j<boundary.size();++j) {
            int i=boundary[j];
            for (int n:{i-1,i+1,i-W,i+W}) if (!clear[n]) {
                room[n]=room[i];
                clear[n]=true;
                boundary.push_back(n);
            }
        }
        Image blurred=room;
        for (int pass=0;pass<6;++pass) {
            for (int i:fill)
                blurred[i]=pack((rgb(room[i-1])+rgb(room[i+1])+rgb(room[i-W])+rgb(room[i+W]))*.25f);
            room.swap(blurred);
        }
    }

    template<class Actor>
    static void play(const Actor &actor) {
        for (int i=0;i<90;++i) {
            float t=i/30.f;
            Image frame=actor.render(t);
            float weight=beat(t,.13f,.29f,2.68f,2.85f);
            if (weight<1)
                for (int j=0;j<W*H;++j) frame[j]=pack(mix(rgb(actor.still[j]),rgb(frame[j]),weight));
            if (fwrite(frame.data(),sizeof(Pixel),frame.size(),stdout)!=frame.size()) std::abort();
        }
    }
};

struct Counter : Gesture {
    Image hand=readImage();
    Matte man, clerk, palm, cuff;
    Counter() {
        man.path(R"(M 59 298 L 60 270 51 267 46 261 48 246
            Q 20 226 36 206 L 40 192 49 177 Q 53 165 70 156 L 72 150
            Q 56 149 52 144 Q 34 144 37 130 Q 31 126 38 117
            Q 31 109 40 104 Q 39 94 51 91 Q 54 80 66 81 Q 72 76 78 78
            Q 84 72 93 76 Q 104 77 103 86 Q 104 91 100 95
            Q 110 100 110 111 Q 124 118 114 122 L 115 131
            Q 123 137 116 146 Q 110 153 97 150 L 98 157 105 161
            Q 114 183 116 209 L 121 258 118 263 118 298 Z)");
        clerk.path(R"(M 229 192 Q 230 183 230 169 L 237 162 247 138
            Q 252 125 274 124 L 276 120 Q 261 118 255 105
            Q 250 103 254 97 L 254 86 Q 243 72 258 60 Q 270 47 296 50
            Q 310 24 332 44 Q 347 58 333 80 Q 344 107 320 119
            L 311 120 Q 307 129 300 119 L 295 120 300 129 Q 320 135 326 155
            L 338 188 Q 341 201 330 208 L 334 217 317 213 249 207 Z)");
        extend(man);
        extend(clerk);
        // The customer's curls straddle the line of the counter. Continue
        // the parquet across the gap and keep the resting forearms fixed.
        for (int y=140;y<156;++y) for (int x=39;x<84;++x) {
            int i=at(x,y);
            float a=ease(39,50,x)*ease(84,77,x)*ease(140,146,y)*ease(155,152,y);
            room[i]=pack(mix(rgb(room[i]),rgb(still[at(124+(x-39)%22,y-5)]),a));
        }
        for (int y=182;y<H;++y) {
            int start=at(y<262?210:0,y);
            std::copy(still.begin()+start,still.begin()+at(0,y+1),room.begin()+start);
        }
        palm.path(R"(M 14 159 L 51 99 Q 70 79 117 54 Q 139 44 133 59
            L 105 78 Q 132 84 162 69 Q 180 64 177 82
            Q 191 76 189 90 Q 152 121 79 129 L 57 165 Z)");
        cuff.path(R"(M 69 234 Q 75 220 94 224 Q 104 227 100 243
            L 110 259 Q 112 271 90 277 Q 82 270 72 251 Z)");
    }

    Image render(float t) const {
        Frame f{room};
        Image skin=still;
        // One short question, then the answer. The jaw follows the vowel peaks.
        auto vowel=[&](float a,float length) {
            return beat(t,a,a+.37f*length,a+.52f*length,a+length);
        };
        float ask=vowel(.35f,.26f)+.57f*vowel(.62f,.18f)+.86f*vowel(.82f,.27f)+vowel(1.13f,.28f);
        float reply=.8f*vowel(1.51f,.28f)+vowel(1.84f,.3f)+.65f*vowel(2.15f,.22f);
        float wave=beat(t,.27f,.82f,1.19f,1.95f);
        float lift=beat(t,.43f,.92f,1.17f,1.63f);
        float accent=beat(t,.93f,1.09f,1.11f,1.35f);
        float lean=beat(t,.22f,.8f,1.19f,2.16f);
        float listen=beat(t,1.66f,2.01f,2.08f,2.55f);
        float nod=beat(t,1.42f,1.7f,1.76f,2.04f)+.53f*beat(t,2,2.23f,2.27f,2.66f);

        float shut=blink(t,1.46f);
        lid(skin,{258.4f,89},2.2f,3,.3f,shut);
        lid(skin,{277.6f,96},2.7f,3.2f,.35f,shut);
        voice(skin,{268,109},6.8f,.23f,reply);
        Skull cashier{{291,84},{265,102},42,Joint({284,119,11},-.097f*nod,.04f*lean,
            -.158f*nod+.052f*lean),{-1.6f*nod,1.4f*nod}};
        f.draw(skin,clerk,[&](float x,float y) {
            V p{x,y};
            V body=p+V{-2.1f*nod,.9f*nod}*ease(182,123,y);
            return mix(body,cashier(x,y),ease(130,119,y));
        },1,1);

        // His far elbow emerges from behind the jacket. Fit a second tweed
        // sleeve to it and attach the hand to a separately turning wrist.
        f.clipL=94;
        V shoulder={68+5*lean,174-2*lift};
        float reach=-.73f+1.45f*beat(t,.33f,.8f,1.26f,1.89f);
        V elbow=shoulder+V{49*sinf(reach),49*cosf(reach)};
        float angle=-.08f-.87f*wave+.32f*accent;
        V wrist=elbow+V{49*cosf(angle),49*sinf(angle)};
        Joint fingers({68,111},0,.35f*wave,angle+.37f+.17f*accent);
        f.draw(hand,palm,[&](float x,float y) {
            return wrist+(fingers({x,y})-V{68,111})*.246f;
        },.92f,2);
        Joint sleeve({84,234},0,0,angle-1.12f);
        f.draw(still,cuff,[&](float x,float y) {
            return elbow+(sleeve({x,y})-V{84,234})*1.15f;
        },.88f,1);

        f.clipL=0;
        float pitch=.12f*lean-.088f*listen-.056f*accent;
        Skull customer{{78,113},{115,118},38,Joint({87,148,14},.02f*ask,.02f*lean,
            pitch+.021f*ask),{5*lean,-2.5f*lift}};
        lid(skin,{107.2f,113.6f},1.6f,3.3f,0,blink(t,1.27f));
        voice(skin,{113,130},3.5f,-.4f,ask);
        f.draw(skin,man,[&](float x,float y) {
            V p{x,y};
            V body=p+V{5*lean,-2.5f*lift}*ease(262,158,y);
            V head=customer(x,y);
            head.y+=1.6f*ask*ease(125,140,y)*ease(88,106,x);
            return mix(body,head,ease(159,149,y));
        },1,1);
        return std::move(f.pixels);
    }
};

struct Coat : Gesture {
    Matte face, arm, blazer;
    Coat() {
        face.path(R"(M 79 107 Q 63 114 47 107 Q 20 99 41 70 Q 48 34 80 36
            Q 98 35 108 51 Q 117 71 111 82 Q 110 98 92 100 L 79 100 Z)");
        arm.path(R"(M 101 111 Q 107 111 119 132 L 120 138 124 139 135 121
            Q 145 113 149 121 Q 154 130 141 133 L 134 136 124 150
            L 121 151 Q 116 163 106 157 Z)");
        blazer.path(R"(M 142 129 L 145 129 147 137 145 142 178 155 Q 188 165 190 181
            L 209 250 193 255 195 259 Q 182 268 168 266 Q 150 277 120 274
            L 120 266 Q 101 267 89 260 L 97 235 Q 94 194 104 172
            Q 106 166 143 142 Z)");

        // The original clean set still matches the shelf and floor. Keep
        // the trouser leg behind the left sleeve when the hem swings away.
        Image clean=readImage();
        for (int y=30;y<282;++y) for (int x=24;x<219;++x) {
            bool clear=false;
            for (int j=y-2;j<=y+2 && !clear;++j)
                for (int i=x-2;i<=x+2;++i) {
                    int n=at(i,j);
                    if (max({face.a[n],arm.a[n],blazer.a[n]})>.12f) { clear=true; break; }
                }
            if (!clear) continue;
            int n=at(x,y);
            room[n]=clean[n];
            if (x>=78 && x<=91 && y>=91 && y<112)
                room[n]=still[at(clamp(x,80,90),104)];
            if (x<=105 && y>=(x>76?109:113) && y<159)
                room[n]=still[at(min(x,102),y)];
            if (x<=101 && y>=163) {
                int seam=y<187 ? 96 : y<228 ? 93 : 85;
                if (x<=seam) room[n]=still[n];
                else {
                    V wool=rgb(still[at(2*seam-x,y)])*(1-.43f*ease(85,103,x));
                    room[n]=pack(mix(wool,rgb(still[n]),ease(265,268,y)));
                }
            }
        }
    }

    Image render(float t) const {
        Frame f{room};
        float raise=beat(t,.35f,1.03f,1.55f,2.32f);
        float look=beat(t,.24f,.84f,1.76f,2.55f);
        float turn=beat(t,.84f,1.35f,1.48f,2.04f);
        Image skin=still;
        float closed=blink(t,.34f)+blink(t,2.12f);
        lid(skin,{93,74},2.7f,3.4f,-.34f,closed,look,look);
        lid(skin,{107.4f,69},1.9f,3.1f,-.28f,closed,0,look);
        Skull head{{76,70},{106,80},40,Joint({85,101,13},-.19f*look,.057f*turn,
            .25f*look),{-1.4f*turn,.6f*look}};
        f.draw(skin,face,head,1,1);

        // Two rigid links meet inside the rolled cuff. Keep the hanger
        // vertical through the grip and let the wool lag the wrist reversal.
        V shoulder={99,116}, elbow={117,147}, grasp={142,125};
        Joint upper(shoulder,0,0,-.47f*raise);
        Joint lower(elbow,0,0,-.52f*raise-.055f*turn);
        V shift=upper(elbow)-elbow;
        V grip=lower(grasp)+shift;
        Joint hand(grasp,.12f*turn,.18f*turn,-.055f*raise);
        f.draw(still,arm,[&](float x,float y) {
            V p{x,y};
            V sleeve=mix(p,upper(p),ease(102,115,x));
            V fingers=grip+(hand(p)-grasp);
            V forearm=mix(lower(p)+shift,fingers,ease(131,140,x));
            return mix(sleeve,forearm,ease(114,123,x));
        },1,1);
        float swing=.074f*beat(t,.39f,.82f,.87f,1.26f)
            -.059f*beat(t,.91f,1.36f,1.46f,1.87f)
            +.041f*beat(t,1.55f,1.98f,2.04f,2.35f)
            -.024f*beat(t,2.14f,2.4f,2.41f,2.69f);
        Joint hanger(grasp,.034f*raise,-.24f*turn,swing);
        f.draw(still,blazer,[&](float x,float y) {
            V p{x,y,9*ease(150,188,y)};
            return grip+(hanger(p)-grasp);
        },1+.025f*turn,1);
        return std::move(f.pixels);
    }
};

struct Mirror : Gesture {
    Matte woman, glass;
    Mirror() {
        glass.path(R"(M 25 57 Q 33 31 53 32 Q 83 31 81 55 L 80 57
            Q 83 77 64 80 L 64 88 Q 78 90 80 100 L 88 110
            Q 89 114 86 121 L 80 137 83 150 Q 88 158 93 197
            L 98 220 Q 91 225 85 226 Q 83 236 66 235 Q 58 241 46 238
            L 41 233 30 233 29 201 40 153 25 139 25 110 45 92
            L 50 90 51 82 Q 26 88 24 75 Z)");
        glass.path("M 23 55 Q 30 51 34 55 L 30 77 23 76 Z");
        glass.path("M 24 109 L 33 109 39 144 27 142 24 134 Z");
        glass.path("M 39 153 L 58 136 61 147 48 155 Z");
        glass.path("M 40 125 L 45 135 46 141 42 146 35 133 Z",true);
        woman.path(R"(M 126 111 L 126 103 Q 118 106 115 98 Q 107 94 110 80
            C 96 50 156 34 162 77 Q 182 82 170 103 Q 162 115 140 106
            L 141 110 Q 155 111 160 120 Q 175 123 173 139 L 169 152 152 170
            Q 170 188 180 268 L 172 271 Q 171 281 139 280
            Q 118 287 108 279 L 93 276 Q 98 231 110 180 L 96 162
            Q 89 139 106 130 Q 109 119 120 118 Z)");
        woman.path("M 150 141 L 159 146 150 160 145 158 Z",true);
        woman.path("M 110 159 L 115 158 116 165 111 169 Z",true);
        extend(glass);
        extend(woman);

        // Continue the narrow gold rim behind her hair. Neither the mirror
        // nor the reflected floor is part of the moving costume.
        for (int y=42;y<114;++y) for (int x=108;x<141;++x) {
            if (woman.a[at(x,y)]>.1f || (y<60 && x>=119 && x<=135))
                room[at(x,y)]=still[at(x-int((y-42)*.035f),39+y%7)];
        }
        for (int y=0;y<250;++y) for (int x=18;x<42;++x) {
            if(x<rim(y)) room[at(x,y)]=still[at(x,y)];
            else if (y<182 && glass.a[at(x,y)]>.1f)
                room[at(x,y)]=still[at(91,min(y,148))];
        }
    }
    static int rim(int y) { return 24+int(.031f*max(0,y-40)); }

    Image render(float t) const {
        Frame f{room};
        Image skin=still;
        float pose=beat(t,.28f,1.03f,1.68f,2.4f);
        float tilt=beat(t,.46f,1.12f,1.65f,2.31f);
        float hip=beat(t,.21f,.91f,1.79f,2.47f);
        float hem=beat(t,.42f,1.18f,1.91f,2.65f);
        float breathe=beat(t,1.02f,1.41f,1.45f,1.96f);
        float closed=blink(t,.43f)+blink(t,1.99f);
        lid(skin,{61,61},2.2f,2.8f,-.18f,closed);
        lid(skin,{75,57},1.75f,2.5f,-.2f,closed);

        // One weight shift seen from both sides. Horizontal motion has
        // the same sign in the glass, while depth and yaw reverse.
        auto poseFigure=[&](bool reflected) {
            float scale=reflected?.855f:1.f;
            float side=reflected?-1.f:1.f;
            V waist=reflected?V{61,138}:V{133,164};
            V neck=reflected?V{57,82}:V{132,105};
            V center=reflected?V{52,58}:V{136,80};
            V offset=V{7*hip,-1.4f*pose}*scale;
            Joint ribs(waist,side*.088f*pose,side*.195f*pose,-.176f*pose);
            V cervical=ribs(neck)+offset;
            Skull head{center,reflected?V{71,65}:V{112,87},scale*34,
                Joint({neck.x,neck.y,11},side*.096f*tilt,side*.13f*tilt,-.29f*tilt+.06f*breathe),
                cervical-neck};
            f.draw(skin,reflected?glass:woman,[&](float x,float y) {
                V p{x,y};
                float vertical=(y-waist.y)/scale;
                V body=ribs(p)+offset;
                V skull=head(x,y);
                V skirt=p+V{7*hip-3.4f*hem,-.3f*hem}*scale;
                skirt.x+=(x-waist.x)*.025f*hem;
                V lower=mix(body,skirt,ease(2,78,vertical));
                V q=mix(lower,skull,ease(neck.y+13,neck.y-2,y));
                // The far elbow starts outside the mirror and stays clipped
                // by its edge as she puts her weight on the opposite side.
                if (reflected && y>90)
                    q.x-=(q.x-x)*ease(42,26,x);
                return mix(q,p,ease(98,121,vertical));
            },1,1);
        };
        poseFigure(true);
        for (int y=0;y<250;++y) for (int x=0;x<rim(y);++x)
            f.pixels[at(x,y)]=still[at(x,y)];
        poseFigure(false);
        return std::move(f.pixels);
    }
};
} // namespace studio

int main(int argc,char **argv) {
    using namespace studio;
    if (argc!=4) return 1;
    string name=argv[1];
    W=atoi(argv[2]);
    H=atoi(argv[3]);
    if (name=="counter") Gesture::play(Counter());
    else if (name=="coat") Gesture::play(Coat());
    else if (name=="mirror") Gesture::play(Mirror());
    else return 1;
}
