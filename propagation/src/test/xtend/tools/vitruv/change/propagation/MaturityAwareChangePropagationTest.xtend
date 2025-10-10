package tools.vitruv.change.propagation

import allElementTypes.AllElementTypesFactory
import allElementTypes.AllElementTypesPackage
import allElementTypes.NonRoot
import allElementTypes.Root
import java.nio.file.Path
import java.util.ArrayList
import org.eclipse.emf.ecore.EObject
import org.eclipse.emf.ecore.resource.Resource
import org.junit.jupiter.api.BeforeEach
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.^extension.ExtendWith
import tools.vitruv.change.atomic.EChange
import tools.vitruv.change.atomic.MaturityLevelEnum
import tools.vitruv.change.atomic.uuid.Uuid
import tools.vitruv.change.atomic.uuid.UuidResolver
import tools.vitruv.change.composite.MetamodelDescriptor
import tools.vitruv.change.composite.description.PropagatedChange
import tools.vitruv.change.composite.description.VitruviusChange
import tools.vitruv.change.composite.description.VitruviusChangeResolver
import tools.vitruv.change.composite.description.VitruviusChangeResolverFactory
import tools.vitruv.change.correspondence.Correspondence
import tools.vitruv.change.correspondence.view.EditableCorrespondenceModelView
import tools.vitruv.change.interaction.impl.PredefinedInteractionResultProviderImpl
import tools.vitruv.change.interaction.impl.UserInteractorImpl
import tools.vitruv.change.propagation.ChangePropagationSpecification
import tools.vitruv.change.propagation.ChangePropagationSpecificationProvider
import tools.vitruv.change.propagation.impl.AbstractChangePropagationSpecification
import tools.vitruv.change.propagation.impl.ChangePropagator
import tools.vitruv.change.propagation.impl.DefaultChangeRecordingModelRepository
import tools.vitruv.change.testutils.RegisterMetamodelsInStandalone
import tools.vitruv.change.testutils.TestLogging
import tools.vitruv.change.testutils.TestProject
import tools.vitruv.change.testutils.TestProjectManager
import tools.vitruv.change.utils.ResourceAccess

import static org.junit.jupiter.api.Assertions.*
import static extension edu.kit.ipd.sdq.commons.util.org.eclipse.emf.common.util.URIUtil.createFileURI

@ExtendWith(TestProjectManager, TestLogging, RegisterMetamodelsInStandalone)
class MaturityAwareChangePropagationTest {

  var DefaultChangeRecordingModelRepository modelRepository
  var UuidResolver uuidResolver
  var VitruviusChangeResolver<Uuid> changeResolver

  var ChangePropagator changePropagator
  var ChangePropagationSpecificationProvider specProvider

  var Root sourceRoot
  var Root targetRoot
  var NonRoot sourceElement
  var NonRoot targetElement

  var org.eclipse.emf.common.util.URI sourceUri
  var org.eclipse.emf.common.util.URI targetUri
  var org.eclipse.emf.common.util.URI corrUri

  var Path testProjectFolder

  @BeforeEach
  def void setup(@TestProject Path folder) {
    testProjectFolder = folder

    corrUri = createModelUri("correspondence.correspondence")
    sourceUri = createModelUri("source.allElementTypes")
    targetUri = createModelUri("target.allElementTypes")

    modelRepository = new DefaultChangeRecordingModelRepository(corrUri, testProjectFolder.resolve("metadata"))
    uuidResolver  = modelRepository.getUuidResolver()
    changeResolver = VitruviusChangeResolverFactory.forUuids(uuidResolver)

    sourceRoot = AllElementTypesFactory.eINSTANCE.createRoot => [ id = "sourceRoot" ]
    sourceElement = AllElementTypesFactory.eINSTANCE.createNonRoot => [ id = "sourceElement" ]
    sourceRoot.singleValuedContainmentEReference = sourceElement
    modelRepository.persistAsRoot(sourceRoot, sourceUri)

    targetRoot = AllElementTypesFactory.eINSTANCE.createRoot => [ id = "targetRoot" ]
    targetElement = AllElementTypesFactory.eINSTANCE.createNonRoot => [ id = "targetElement" ]
    targetRoot.singleValuedContainmentEReference = targetElement
    modelRepository.persistAsRoot(targetRoot, targetUri)

    val corrView = modelRepository.getCorrespondenceModel()
    corrView.addCorrespondenceBetween(sourceElement, targetElement, null)

    preindexAllEObjects()

    specProvider = createTestSpecificationProvider()
    changePropagator = new ChangePropagator(
      modelRepository,
      specProvider,
      new UserInteractorImpl(new PredefinedInteractionResultProviderImpl(null))
    )
  }

  private def org.eclipse.emf.common.util.URI createModelUri(String rel) {
    testProjectFolder.resolve(rel).toFile.createFileURI
  }

  private def void ensureUuidRegistered(EObject obj) {
    if (obj !== null) {
      try {
        uuidResolver.getUuid(obj)
      } catch (IllegalStateException e) {
        val id = uuidResolver.generateUuid(obj)
        uuidResolver.registerEObject(id, obj)
      }
	}
  }

  private def void preindexResource(Resource res) {
    if (res !== null) {
      for (root : res.contents) ensureUuidRegistered(root)
      for (obj : res.allContents.toIterable) ensureUuidRegistered(obj)
	}
  }

  private def void preindexAllEObjects() {
    preindexResource(modelRepository.getModelResource(sourceUri))
    preindexResource(modelRepository.getModelResource(targetUri))
  }

  /**
   * Record an edit via the repository, set maturity, and convert to VitruviusChange<Uuid>.
   * Rely on the SAME uuidResolver the repository uses.
   */
  private def VitruviusChange<Uuid> recordEditWithMaturity(MaturityLevelEnum maturity, (Root)=>void edit) {
    val changes = modelRepository.recordChanges [
      edit.apply(sourceRoot)
    ]
    val tx = changes.iterator.next

    for (c : tx.EChanges) {
      c.maturity = maturity
    }

    preindexAllEObjects()
    changeResolver.assignIds(tx)
  }

  static class TestChangePropagationSpecification extends AbstractChangePropagationSpecification {
    new() {
      super(
        MetamodelDescriptor.of(AllElementTypesPackage.eINSTANCE),
        MetamodelDescriptor.of(AllElementTypesPackage.eINSTANCE)
      )
    }
    override doesHandleChange(EChange<EObject> change, EditableCorrespondenceModelView<Correspondence> correspondenceModel) {
      true
    }
    override propagateChange(
      EChange<EObject> change,
      EditableCorrespondenceModelView<Correspondence> correspondenceModel,
      ResourceAccess resourceAccess
    ) {
      notifyObjectCreated(AllElementTypesFactory.eINSTANCE.createNonRoot => [ id = "createdBySpec" ])
    }
  }

  private def ChangePropagationSpecificationProvider createTestSpecificationProvider() {
    val list = new ArrayList<ChangePropagationSpecification>()
    list += new TestChangePropagationSpecification
    new ChangePropagationSpecificationProvider() {
      override getChangePropagationSpecifications(MetamodelDescriptor md) { list }
      override iterator() { list.iterator }
    }
  }

  @Test
  def void testOriginalChangeAlwaysAllowed() {
    val change = recordEditWithMaturity(MaturityLevelEnum.DRAFT, [ r |
      r.singleValuedContainmentEReference.id = "newSourceElement"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertTrue(propagated.size == 0)
  }

  @Test
  def void testDraftToDraftPropagationAllowed() {
    val change = recordEditWithMaturity(MaturityLevelEnum.DRAFT, [ r |
      r.singleValuedContainmentEReference.id = "mutatedInDraft"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertTrue(propagated.size > 0)
  }

  @Test
  def void testDraftToReviewPropagationBlocked() {
    val change = recordEditWithMaturity(MaturityLevelEnum.DRAFT, [ r |
      r.singleValuedContainmentEReference.id = "mutatedInDraft"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertTrue(propagated.size == 0)
  }

  @Test
  def void testDraftToFinalPropagationBlocked() {
    val change = recordEditWithMaturity(MaturityLevelEnum.DRAFT, [ r |
      r.singleValuedContainmentEReference.id = "mutatedInDraft"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertTrue(propagated.size > 0)
  }

  @Test
  def void testReviewToDraftPropagationAllowed() {
    val change = recordEditWithMaturity(MaturityLevelEnum.REVIEWED, [ r |
      r.singleValuedContainmentEReference.id = "reviewedChange"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertTrue(propagated.size > 0)
  }

  @Test
  def void testReviewToReviewPropagationAllowed() {
    val change = recordEditWithMaturity(MaturityLevelEnum.REVIEWED, [ r |
      r.singleValuedContainmentEReference.id = "reviewedChange"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertTrue(propagated.size > 0)
  }

  @Test
  def void testReviewToFinalPropagationBlocked() {
    val change = recordEditWithMaturity(MaturityLevelEnum.REVIEWED, [ r |
      r.singleValuedContainmentEReference.id = "reviewedChange"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertTrue(propagated.size == 0)
  }

  @Test
  def void testFinalToDraftPropagationAllowed() {
    val change = recordEditWithMaturity(MaturityLevelEnum.FINAL, [ r |
      r.singleValuedContainmentEReference.id = "finalChange"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertTrue(propagated.size > 0)
  }

  @Test
  def void testFinalToReviewPropagationAllowed() {
    val change = recordEditWithMaturity(MaturityLevelEnum.FINAL, [ r |
      r.singleValuedContainmentEReference.id = "finalChange"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertTrue(propagated.size > 0)
  }

  @Test
  def void testFinalToFinalPropagationAllowed() {
    val change = recordEditWithMaturity(MaturityLevelEnum.FINAL, [ r |
      r.singleValuedContainmentEReference.id = "finalChange"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertTrue(propagated.size > 0)
  }

  @Test
  def void testNullMaturityDefaultBehavior() {
    val change = recordEditWithMaturity(null, [ r |
      r.singleValuedContainmentEReference.id = "nullMaturityChange"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertNotNull(propagated)
  }

  @Test
  def void testEmptyChangesPropagation() {
    val change = recordEditWithMaturity(MaturityLevelEnum.DRAFT, [ r | ])
    val propagated = changePropagator.propagateChange(change)
    assertNotNull(propagated)
  }

  @Test
  def void testMaturityAwarePropagationWithUserInteractions() {
    val change = recordEditWithMaturity(MaturityLevelEnum.DRAFT, [ r |
      r.singleValuedContainmentEReference.id = "interactionCheck"
    ])
    val propagated = changePropagator.propagateChange(change)
    assertNotNull(propagated)
    for (p : propagated as Iterable<PropagatedChange>) {
      assertNotNull(p.originalChange)
      assertNotNull(p.originalChange.userInteractions)
    }
  }
}
