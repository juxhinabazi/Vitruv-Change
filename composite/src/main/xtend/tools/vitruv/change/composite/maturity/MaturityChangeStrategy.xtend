package tools.vitruv.change.composite.maturity

import java.util.List
import tools.vitruv.change.composite.description.TransactionalChange

/**
 * Strategy interface for handling maturity-based operations on TransactionalChanges.
 */
interface MaturityChangeStrategy {
	/**
	 * Splits a list of TransactionalChanges based on the maturity levels of their contained EChanges.
	 * Each resulting TransactionalChange will contain only EChanges with the same maturity level.
	 * The order of changes should be preserved.
	 * 
	 * @param transactionalChanges the list of TransactionalChanges to process
	 * @return a list of TransactionalChanges where each contains EChanges with the same maturity level
	 */
	def <Element> List<TransactionalChange<Element>> splitByMaturity(List<TransactionalChange<Element>> transactionalChanges)
}
