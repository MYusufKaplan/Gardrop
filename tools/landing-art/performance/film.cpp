#include "reveal.h"
#include "decision.h"
#include "scan.h"
#include "call.h"
#include "closet.h"
#include "snap.h"
#include "chair.h"
using namespace studio;

int main(int argc,char **argv) {
    if (argc!=4) {
        fprintf(stderr,"usage: film shot frames fps\n");
        return 1;
    }
    string name=argv[1];
    int count=atoi(argv[2]), fps=atoi(argv[3]);
    if (name=="chair-tall") std::swap(W,H);
    auto play=[&](const auto &puppet) {
        // Each worker has its own frame buffer. The pipe stays in shot order.
        #pragma omp parallel for ordered schedule(dynamic,1) num_threads(5)
        for(int i=0;i<count;i++) {
            Image img=puppet.render(float(i)/fps);
            #pragma omp ordered
            if(fwrite(img.data(),sizeof(Pixel),img.size(),stdout)!=img.size()) std::abort();
        }
    };
    if(name=="chair"||name=="chair-tall") play(Chair(name=="chair-tall"));
    else if(name=="snap" || name=="snap-tall") play(Snap(name=="snap-tall"));
    else if(name=="closet" || name=="closet-tall") play(Closet(name=="closet-tall"));
    else if(name=="call") play(Call());
    else if(name=="scan" || name=="scan-tall") play(Scan(name=="scan-tall"));
    else if(name=="decision" || name=="decision-tall") play(Decision(name=="decision-tall"));
    else if(name=="reveal") play(Reveal());
    else return 1;
    return 0;
}
