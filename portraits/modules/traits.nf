params.traitar_nvoters = 5

process traits_analysis {
	label "tiny"
	tag "${genome_id}"


	input:
	tuple val(genome_id), path(genome_fasta), path(proteins), path(emapper_output)  //, path(pfam_matrix), path(ko_matrix)
	path(pfam_clade_map)
	path("genomespot_models")
	path("bacdive_ai_models")
	path("micropherret_models")
	path("traitar_models")


	output:
	tuple val(genome_id), path("${genome_id}/genomespot/*.predictions.tsv"), emit: genomespot_predictions, optional: true
	tuple val(genome_id), path("${genome_id}/bacdive_ai/*.BacDiveAI.*.tsv.gz"), emit: bacdive_ai_predictions, optional: true
	tuple val(genome_id), path("${genome_id}/micropherret/*.MICROPHERRET.*.tsv.gz"), emit: micropherret_predictions, optional: true
	tuple val(genome_id), path("${genome_id}/traitar/*.tsv.gz"), emit: traitar_predictions, optional: true
	tuple val(genome_id), path("${genome_id}/e2m/*.KEGG_ko.tsv.gz"), emit: ko_matrix, optional: true
	tuple val(genome_id), path("${genome_id}/e2m/*.PFAMs.tsv.gz"), emit: pfam_matrix, optional: true
	tuple val(genome_id), val("TRAITS_ANALYSIS_DONE"), emit: sentinel


	script:
	def pfam_matrix = "${genome_id}/e2m/${genome_id}.emapper.PFAMs.tsv.gz"
	// SAMEA112490496.psa_megahit.semibin.00107.annotation.tsv.emapper.PFAMs.tsv.gz
	def ko_matrix = "${genome_id}/e2m/${genome_id}.emapper.KEGG_ko.tsv.gz"
	// SAMEA112490496.psa_megahit.semibin.00107.annotation.tsv.emapper.KEGG_ko.tsv.gz

	"""
	set -e -o pipefail

	mkdir -p ${genome_id}/e2m
	emapper2matrix.py --sample ${genome_id} --input-file ${emapper_output} --pfam-map-file ${pfam_clade_map} --outdir ${genome_id}/e2m

	mkdir -p ${genome_id}/genomespot/
	${params.genomespot_python} -m genome_spot.genome_spot \
	--models genomespot_models/ \
    --contigs ${genome_fasta} \
    --proteins ${proteins} \
    --output ${genome_id}/genomespot/${genome_id}.genomespot


	if [[ -f ${pfam_matrix} ]]; then
		mkdir -p ${genome_id}/bacdive_ai/
		PFAM2BacDive-AI.py --pfam-matrix ${pfam_matrix} --model-dir bacdive_ai_models/ --outdir ${genome_id}/bacdive_ai
		find ${genome_id}/bacdive_ai/ -type f | xargs -I{} sh -c 'mv {} \$(dirname {})/${genome_id}.\$(basename {})'

		mkdir -p ${genome_id}/traitar/
		PFAM2Traitar.py --pfam-matrix ${pfam_matrix} --model-dir traitar_models/ --outdir ${genome_id}/traitar/ --voters ${params.traitar_nvoters}
		find ${genome_id}/traitar/ -type f | xargs -I{} sh -c 'mv {} \$(dirname {})/${genome_id}.\$(basename {})'
	fi
	
	if [[ -f ${ko_matrix} ]]; then	
		mkdir -p ${genome_id}/micropherret/
		KO2MICROPHERRET.py --ko-matrix ${ko_matrix} --model-dir micropherret_models/ --outdir ${genome_id}/micropherret &> warnings.txt || :

		if [[ ! -f ${genome_id}/micropherret/MICROPHERRET.prob.tsv.gz ]]; then
		touch warnings.txt
		gzip -c warnings.txt > ${genome_id}/micropherret/MICROPHERRET.prob.tsv.gz
		fi

		find ${genome_id}/micropherret -type f | xargs -I{} sh -c 'mv {} \$(dirname {})/${genome_id}.\$(basename {})'
	fi

	sleep 300
	"""

}